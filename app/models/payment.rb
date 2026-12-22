# A buyer's Kinko payment for an accepted negotiation. The money lands in Iron
# Cars Shop's Kinko business account; the shop keeps PLATFORM_FEE_PERCENT and
# the rest (seller_amount_cents) is the seller's share.
class Payment < ApplicationRecord
  PLATFORM_FEE_PERCENT = 10

  belongs_to :negotiation

  enum :status, { pending: "pending", paid: "paid", canceled: "canceled", expired: "expired" }

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :kinko_checkout_url, format: { with: %r{\Ahttps?://\S+\z} }, allow_nil: true

  before_validation :split_amount, on: :create

  broadcasts_refreshes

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

  # Applies a Kinko charge object (from a webhook or a GET). Only a pending
  # payment moves, so a repeated webhook delivery changes nothing.
  # Returns whether the status changed.
  def sync_with_kinko!(charge)
    return false unless pending? && charged? && charge.fetch("id") == kinko_charge_id

    case charge.fetch("status")
    when "paid" then update!(status: :paid, paid_at: charge["paid_at"] || Time.current)
    when "canceled", "expired" then update!(status: charge.fetch("status"))
    else return false
    end

    true
  end

  # Asks Kinko for the charge instead of trusting a redirect or the local clock.
  def refresh_from_kinko!(kinko: Kinko::Client.new)
    pending? && charged? && sync_with_kinko!(kinko.retrieve_charge(kinko_charge_id))
  end

  def kinko_qr_code_url(kinko: Kinko::Client.new)
    kinko.qr_code_url(kinko_code) if kinko_code
  end

  private

  def split_amount
    return unless amount_cents

    self.platform_fee_cents = (amount_cents * PLATFORM_FEE_PERCENT / 100.0).round
    self.seller_amount_cents = amount_cents - platform_fee_cents
  end

  def description
    "Iron Cars Shop: #{negotiation.vehicle.full_name}".truncate(140)
  end
end
