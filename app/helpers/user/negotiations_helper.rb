module User::NegotiationsHelper
  def cents_to_currency(cents)
    number_to_currency(cents.to_i / 100.0)
  end

  def unpayable_payment_title(payment)
    if payment.canceled? then "This payment was canceled"
    elsif payment.charged? then "This payment code expired"
    else "No payment code yet"
    end
  end

  PAYOUT_FAILURE_REASONS = {
    "seller_account_missing" => "The seller has no Kinko account set",
    "account_not_found" => "Kinko doesn't know the seller's account number",
    "same_account" => "The seller's account is Iron Cars Shop's own",
    "insufficient_funds" => "Iron Cars Shop's Kinko balance is too low"
  }.freeze

  PAYOUT_BADGES = {
    "paid" => [ "Received", :paid ], "pending" => [ "On its way", :talking ],
    "failed" => [ "Refused", :failed ], "canceled" => [ "Held: refunded", :rejected ]
  }.freeze

  def payout_badge(payout)
    label, stage = PAYOUT_BADGES.fetch(payout&.status, [ "No payout", :rejected ])
    tag.span label, class: "stage stage--#{stage}", title: (payout_failure_reason(payout) if payout)
  end

  def payout_failure_reason(payout)
    return if payout.failure_code.blank?

    PAYOUT_FAILURE_REASONS.fetch(payout.failure_code, payout.failure_code.humanize)
  end
end
