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

  def payout_failure_reason(payout)
    return if payout.failure_code.blank?

    PAYOUT_FAILURE_REASONS.fetch(payout.failure_code, payout.failure_code.humanize)
  end
end
