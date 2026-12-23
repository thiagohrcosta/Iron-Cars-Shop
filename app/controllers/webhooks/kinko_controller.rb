# Receives the signed events Kinko sends to Iron Cars Shop's business account:
# payment_request.* for buyers' charges and payout.* for sellers' payouts.
# A delivery can repeat; the models ignore what they already applied.
class Webhooks::KinkoController < ActionController::API
  def create
    event = Kinko::Client.new.construct_event(payload: request.raw_post, signature: request.headers["Kinko-Signature"])
    data = event.fetch("data")

    case event.fetch("type")
    when /\Apayment_request\./ then Payment.find_by(kinko_charge_id: data["id"])&.sync_with_kinko!(data)
    when /\Apayout\./ then Payout.find_by(id: data["external_reference"])&.sync_with_kinko!(data)
    end

    head :ok
  rescue Kinko::Client::Error, JSON::ParserError, KeyError => error
    Rails.logger.warn("Kinko webhook rejected: #{error.message}")
    head :bad_request
  end
end
