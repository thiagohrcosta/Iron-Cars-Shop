# The seller's share of a paid Payment, sent from Iron Cars Shop's Kinko
# account to the seller's. Created with the payment's "paid" transition, so
# there is exactly one per payment, and sent by PayoutTransferJob after commit.
class Payout < ApplicationRecord
  STALLED_AFTER = 15.minutes
  # Refusals that a new destination can fix: Kinko never recorded the payout,
  # so the same Idempotency-Key can carry the seller's corrected account.
  DESTINATION_FAILURES = %w[seller_account_missing account_not_found same_account].freeze

  belongs_to :payment
  has_one :negotiation, through: :payment

  enum :status, { pending: "pending", paid: "paid", failed: "failed", canceled: "canceled" }

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }

  scope :stalled, -> { pending.where(updated_at: ..STALLED_AFTER.ago) }
  scope :needing_attention, -> { where(status: %w[pending failed]).order(:created_at) }

  after_create_commit :transfer_later
  after_update_commit -> { negotiation.broadcast_offer_state }, if: :saved_change_to_status?

  def transfer_later
    PayoutTransferJob.perform_later(self)
  end

  # Sends the money. Kinko answers paid or refuses; a refusal is recorded so an
  # admin can fix and retry it, while a timeout or a 5xx raises so the job
  # retries with the same key.
  def transfer!(kinko: Kinko::Client.new)
    return unless pending?
    return fail_with!("seller_account_missing") if destination_account_uuid.blank?

    sync_with_kinko!(kinko.create_payout(
      destination_account_uuid: destination_account_uuid, amount_cents: amount_cents,
      description: description, external_reference: id.to_s, idempotency_key: idempotency_key,
      metadata: { payment_id: payment_id.to_s, negotiation_id: payment.negotiation_id.to_s }
    ))
  rescue Kinko::Client::Error => error
    raise if error.retryable?

    fail_with!(error.code || "kinko_error")
  end

  # Applies a Kinko payout object, from the create response or a payout.* webhook.
  def sync_with_kinko!(kinko_payout)
    return false if paid? || canceled? || kinko_payout.fetch("external_reference") != id.to_s

    case kinko_payout.fetch("status")
    when "paid"
      update!(status: :paid, kinko_payout_id: kinko_payout.fetch("id"), paid_at: kinko_payout["paid_at"] || Time.current,
              failure_code: nil)
    when "failed"
      update!(status: :failed, kinko_payout_id: kinko_payout.fetch("id"), failure_code: kinko_payout["failure_code"])
    else return false
    end

    true
  end

  # An admin sends a failed payout again, once the cause is fixed (funds added,
  # seller's account corrected).
  def retry!
    raise ArgumentError, "Only failed payouts can be retried" unless failed?

    self.destination_account_uuid = negotiation.seller.kinko_account_uuid if failure_code.in?(DESTINATION_FAILURES)
    update!(status: :pending, failure_code: nil)
    transfer_later
  end

  # A refund arrived before the seller was paid: hold the money back.
  def cancel!
    update!(status: :canceled) unless paid?
  end

  private

  def fail_with!(code)
    update!(status: :failed, failure_code: code)
  end

  def idempotency_key
    "iron-cars-payout-#{id}"
  end

  def description
    "Iron Cars Shop sale: #{negotiation.vehicle.full_name}".truncate(140)
  end
end
