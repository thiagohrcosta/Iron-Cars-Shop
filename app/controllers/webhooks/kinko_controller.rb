# Receives the signed payment_request.* events Kinko sends to Iron Cars Shop's
# business account. A delivery can repeat; Payment#sync_with_kinko! ignores it.
class Webhooks::KinkoController < ActionController::API
  def create
    event = Kinko::Client.new.construct_event(payload: request.raw_post, signature: request.headers["Kinko-Signature"])
    payment = Payment.find_by(kinko_charge_id: event.dig("data", "id"))
    payment.negotiation.broadcast_offer_state if payment&.sync_with_kinko!(event.fetch("data"))

    head :ok
  rescue Kinko::Client::Error, JSON::ParserError, KeyError => error
    Rails.logger.warn("Kinko webhook rejected: #{error.message}")
    head :bad_request
  end
end
