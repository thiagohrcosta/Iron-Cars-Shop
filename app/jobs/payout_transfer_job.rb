class PayoutTransferJob < ApplicationJob
  queue_as :default

  # Kinko didn't answer or failed (5xx): the same Idempotency-Key never pays twice.
  retry_on Kinko::Client::Error, wait: :polynomially_longer, attempts: 10

  def perform(payout)
    payout.transfer!
  end
end
