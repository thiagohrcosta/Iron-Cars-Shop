# A buyer's Kinko payment for an accepted negotiation. The money lands in Iron
# Cars Shop's Kinko business account; the shop keeps PLATFORM_FEE_PERCENT and
# pays the rest (seller_amount_cents) out to the seller as soon as it's paid.
class Payment < ApplicationRecord
  PLATFORM_FEE_PERCENT = 10
  RECONCILE_WINDOW = 31.days # Kinko charges expire within 30 days

  belongs_to :negotiation
  has_one :payout, dependent: :restrict_with_exception

  enum :status, { pending: "pending", paid: "paid", canceled: "canceled", expired: "expired" }

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :kinko_checkout_url, format: { with: %r{\Ahttps?://\S+\z} }, allow_nil: true

  before_validation :split_amount, on: :create

  scope :awaiting_kinko, -> { pending.where.not(kinko_charge_id: nil).where(created_at: RECONCILE_WINDOW.ago..) }

  # Real sales only: a test mode charge is paid without moving any money.
  scope :sales, -> { paid.where(livemode: true) }

  broadcasts_refreshes
  after_update_commit -> { negotiation.broadcast_offer_state }, if: :saved_change_to_status?

  def self.platform_fee_for(amount_cents)
    (amount_cents * PLATFORM_FEE_PERCENT / 100.0).round
  end

  def self.seller_share_of(amount_cents)
    amount_cents - platform_fee_for(amount_cents)
  end

  # Catches up on webhooks Kinko couldn't deliver.
  def self.reconcile_with_kinko(kinko: Kinko::Client.new)
    awaiting_kinko.find_each do |payment|
      payment.refresh_from_kinko!(kinko: kinko)
    rescue Kinko::Client::Error => error
      Rails.logger.warn("Kinko reconciliation skipped payment #{payment.id}: #{error.message}")
    end
  end

  def charged?
    kinko_charge_id.present?
  end

  # The pending charge's code stopped working, but Kinko's webhook hasn't said so yet.
  def lapsed?
    pending? && expires_at&.past?
  end

  # Creates the Kinko charge the buyer pays with a code, a QR code or the
  # hosted checkout. Safe to call again: Kinko replays the same charge.
  def request_charge!(success_url:, cancel_url:, kinko: Kinko::Client.new)
    return self if charged?

    charge = kinko.create_charge(
      amount_cents: amount_cents, description: description, external_reference: id.to_s,
      idempotency_key: "iron-cars-payment-#{id}", success_url: success_url, cancel_url: cancel_url,
      metadata: { negotiation_id: negotiation_id.to_s }
    )
    update!(kinko_charge_id: charge.fetch("id"), kinko_code: charge.fetch("code"),
            kinko_checkout_url: charge.fetch("checkout_url"), livemode: charge.fetch("livemode"),
            expires_at: charge["expires_at"])
    self
  end

  # Applies a Kinko charge object (from a webhook or a GET). Status moves only
  # out of pending and refunds only grow, so a repeated webhook delivery
  # changes nothing. Returns whether anything changed.
  # The row lock serializes the webhook and a buyer returning from checkout,
  # so only one of them settles the payment and creates the payout.
  def sync_with_kinko!(charge)
    return false unless charged? && charge.fetch("id") == kinko_charge_id

    with_lock { paid? ? record_refund!(charge) : settle!(charge) }
  end

  # Asks Kinko for the charge instead of trusting a redirect or the local clock.
  def refresh_from_kinko!(kinko: Kinko::Client.new)
    pending? && charged? && sync_with_kinko!(kinko.retrieve_charge(kinko_charge_id))
  end

  def kinko_qr_code_url(kinko: Kinko::Client.new)
    kinko.qr_code_url(kinko_code) if kinko_code
  end

  private

  def settle!(charge)
    return false unless pending?

    case charge.fetch("status")
    when "paid" then mark_paid!(at: charge["paid_at"] || Time.current)
    when "canceled", "expired" then update!(status: charge.fetch("status"))
    else return false
    end

    true
  end

  # The seller's payout is born with the paid status, in one transaction, so a
  # paid payment always has exactly one (the unique index enforces it).
  def mark_paid!(at:)
    transaction do
      update!(status: :paid, paid_at: at)
      create_payout!(amount_cents: seller_amount_cents, destination_account_uuid: negotiation.seller.kinko_account_uuid)
    end
  end

  # Kinko takes refunds from the shop's balance. One that arrives before the
  # seller was paid holds the payout back for an admin to decide.
  def record_refund!(charge)
    refunded_cents = charge["amount_refunded_cents"].to_i
    return false unless refunded_cents > amount_refunded_cents

    transaction do
      update!(amount_refunded_cents: refunded_cents)
      payout&.cancel!
    end
    true
  end

  def split_amount
    return unless amount_cents

    self.platform_fee_cents = self.class.platform_fee_for(amount_cents)
    self.seller_amount_cents = self.class.seller_share_of(amount_cents)
  end

  def description
    "Iron Cars Shop: #{negotiation.vehicle.full_name}".truncate(140)
  end
end
