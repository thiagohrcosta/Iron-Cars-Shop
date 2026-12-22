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
end
