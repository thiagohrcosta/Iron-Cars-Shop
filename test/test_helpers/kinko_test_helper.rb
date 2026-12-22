# Stands in for Kinko::Client so tests never reach the network. It answers like
# Kinko's merchant API: create_charge returns a pending charge, and pay/expire
# change what retrieve_charge returns next.
module KinkoTestHelper
  WEBHOOK_SECRET = "kinko_whsec_test".freeze

  class FakeKinko
    attr_reader :created

    def initialize
      @created = []
      @charges = {}
    end

    def create_charge(**params)
      @created << params
      id = "charge-#{params.fetch(:idempotency_key)}"
      @charges[id] ||= {
        "id" => id, "object" => "payment_request", "status" => "pending", "livemode" => false,
        "amount_cents" => params.fetch(:amount_cents), "code" => "KNK1 #{id.upcase.last(8)}",
        "checkout_url" => "http://kinko.test/pay/#{id}", "expires_at" => 1.day.from_now.iso8601,
        "external_reference" => params.fetch(:external_reference), "paid_at" => nil
      }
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

  # An accepted negotiation: the buyer offered $32,000 and the seller took it.
  def create_accepted_negotiation
    seller = create_user("seller-#{SecureRandom.hex(4)}@example.com", "Kinko Seller")
    buyer = create_user("buyer-#{SecureRandom.hex(4)}@example.com", "Kinko Buyer")
    vehicle = create_vehicle(seller, price_cents: 3_500_000)
    listing = VehicleListing.create!(vehicle: vehicle, seller: seller, status: :published)
    Negotiation.open!(listing: listing, buyer: buyer).tap do |negotiation|
      negotiation.submit_offer!(by: buyer, price_cents: 3_200_000)
      negotiation.accept!(by: seller)
    end
  end
end
