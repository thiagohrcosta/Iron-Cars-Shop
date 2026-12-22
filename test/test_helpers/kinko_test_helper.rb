# Stands in for Kinko::Client so tests never reach the network. It answers like
# Kinko's merchant API: create_charge returns a pending charge, pay/expire/refund
# change what retrieve_charge returns next, and create_payout pays at once
# (or refuses like Kinko after refuse_payouts_with).
module KinkoTestHelper
  WEBHOOK_SECRET = "kinko_whsec_test".freeze

  class FakeKinko
    attr_reader :created, :payouts

    def initialize
      @created = []
      @charges = {}
      @payouts = []
      @payout_refusal = nil
    end

    def create_charge(**params)
      @created << params
      id = "charge-#{params.fetch(:idempotency_key)}"
      @charges[id] ||= {
        "id" => id, "object" => "payment_request", "status" => "pending", "livemode" => false,
        "amount_cents" => params.fetch(:amount_cents), "code" => "KNK1 #{id.upcase.last(8)}",
        "checkout_url" => "http://kinko.test/pay/#{id}", "expires_at" => 1.day.from_now.iso8601,
        "external_reference" => params.fetch(:external_reference), "paid_at" => nil, "amount_refunded_cents" => 0
      }
    end

    def create_payout(**params)
      @payouts << params
      raise @payout_refusal if @payout_refusal

      {
        "id" => "payout-#{params.fetch(:idempotency_key)}", "object" => "payout", "status" => "paid",
        "amount_cents" => params.fetch(:amount_cents), "destination_account_uuid" => params.fetch(:destination_account_uuid),
        "external_reference" => params.fetch(:external_reference), "paid_at" => Time.current.iso8601
      }
    end

    def refuse_payouts_with(code, http_status: 422)
      @payout_refusal = Kinko::Client::Error.new("Kinko #{code}", code: code, http_status: http_status)
    end

    def accept_payouts
      @payout_refusal = nil
    end

    def retrieve_charge(id)
      @charges.fetch(id)
    end

    def qr_code_url(code)
      "http://kinko.test/qr/#{ERB::Util.url_encode(code)}"
    end

    def pay(id, at: Time.current)
      @charges.fetch(id).merge!("status" => "paid", "paid_at" => at.iso8601)
    end

    def expire(id)
      @charges.fetch(id).merge!("status" => "expired")
    end

    def refund(id, amount_cents)
      @charges.fetch(id).merge!("amount_refunded_cents" => amount_cents)
    end
  end

  def with_fake_kinko(fake = FakeKinko.new, &block)
    Kinko::Client.stub(:new, fake) { block.call(fake) }
  end

  def kinko_webhook_client
    Kinko::Client.new(api_url: "http://kinko.test", secret_key: "kinko_sk_test_x", webhook_secret: WEBHOOK_SECRET)
  end

  def kinko_signature(payload, secret: WEBHOOK_SECRET, at: Time.current)
    "t=#{at.to_i},v1=#{OpenSSL::HMAC.hexdigest("SHA256", secret, "#{at.to_i}.#{payload}")}"
  end

  SELLER_KINKO_ACCOUNT = "0b8f8a3e-5f0c-4a52-9d53-0e3a3b1f7c11".freeze

  # An accepted negotiation: the buyer offered $32,000 and the seller, who has
  # a Kinko account to be paid on, took it.
  def create_accepted_negotiation(seller_kinko_account: SELLER_KINKO_ACCOUNT)
    seller = create_user("seller-#{SecureRandom.hex(4)}@example.com", "Kinko Seller", kinko_account_uuid: seller_kinko_account)
    buyer = create_user("buyer-#{SecureRandom.hex(4)}@example.com", "Kinko Buyer")
    vehicle = create_vehicle(seller, price_cents: 3_500_000)
    listing = VehicleListing.create!(vehicle: vehicle, seller: seller, status: :published)
    Negotiation.open!(listing: listing, buyer: buyer).tap do |negotiation|
      negotiation.submit_offer!(by: buyer, price_cents: 3_200_000)
      negotiation.accept!(by: seller)
    end
  end
end
