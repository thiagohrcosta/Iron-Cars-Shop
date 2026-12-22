# Once the seller accepts an offer, the buyer pays the agreed price with Kinko.
# A negotiation keeps every attempt; only the latest one is current.
module Negotiation::Payable
  extend ActiveSupport::Concern

  included do
    has_many :payments, dependent: :restrict_with_exception
  end

  def current_payment
    payments.order(:created_at).last
  end

  def paid?
    payments.paid.exists?
  end

  # Returns the buyer's charged payment: the pending one, or a new one when
  # there is none or Kinko says the last one expired or was canceled.
  def start_payment!(by:, success_url:, cancel_url:)
    raise Negotiation::InvalidTransition, "Only the buyer can pay for an accepted offer." unless buyer?(by) && accepted?

    payment = current_payment
    payment.refresh_from_kinko! if payment&.lapsed?
    raise Negotiation::InvalidTransition, "This vehicle is already paid." if payment&.paid?

    payment = payments.create!(amount_cents: price_cents.round) unless payment&.pending?
    payment.request_charge!(success_url: success_url, cancel_url: cancel_url)
  rescue ActiveRecord::RecordNotUnique
    # A concurrent request (a double click) created the pending payment first.
    current_payment.request_charge!(success_url: success_url, cancel_url: cancel_url)
  end
end
