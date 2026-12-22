class User::Negotiations::PaymentsController < ApplicationController
  include NegotiationScoped

  rescue_from Kinko::Client::Error do |error|
    Rails.logger.error("Kinko charge failed for negotiation #{@negotiation.id}: #{error.message}")
    redirect_to user_negotiation_path(@negotiation), alert: "Kinko is unavailable right now. Please try again in a moment."
  end

  def show
    @payment = @negotiation.payments.order(:created_at).last!
    @payment.refresh_from_kinko! if returning_from_checkout?
  end

  def create
    @negotiation.start_payment!(by: current_user,
                                success_url: user_negotiation_payment_url(@negotiation),
                                cancel_url: user_negotiation_url(@negotiation))
    @negotiation.broadcast_offer_state
    redirect_to user_negotiation_payment_path(@negotiation)
  end

  private

  # Kinko's hosted checkout appends ?payment_request=<id> to the success URL.
  # The redirect proves nothing, so the page asks Kinko for the charge.
  def returning_from_checkout?
    params[:payment_request].present? && @payment.pending?
  end
end
