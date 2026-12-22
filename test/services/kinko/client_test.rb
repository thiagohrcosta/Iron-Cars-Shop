require "test_helper"

class Kinko::ClientTest < ActiveSupport::TestCase
  setup do
    @client = kinko_webhook_client
    @payload = { id: "evt_1", type: "payment_request.paid", data: { id: "charge-1", status: "paid" } }.to_json
  end

  test "construct_event accepts a fresh, correctly signed payload" do
    event = @client.construct_event(payload: @payload, signature: kinko_signature(@payload))

    assert_equal "payment_request.paid", event["type"]
  end

  test "construct_event accepts either signature right after a secret rotation" do
    rotated = "#{kinko_signature(@payload, secret: "kinko_whsec_old")},v1=#{kinko_signature(@payload).split("v1=").last}"

    assert_equal "evt_1", @client.construct_event(payload: @payload, signature: rotated)["id"]
  end

  test "construct_event rejects a tampered body, a wrong secret, a stale timestamp or no header" do
    signature = kinko_signature(@payload)

    [
      [ @payload.sub("paid", "PAID"), signature ],
      [ @payload, kinko_signature(@payload, secret: "kinko_whsec_wrong") ],
      [ @payload, kinko_signature(@payload, at: 10.minutes.ago) ],
      [ @payload, nil ]
    ].each do |payload, header|
      assert_raises(Kinko::Client::Error) { @client.construct_event(payload: payload, signature: header) }
    end
  end

  test "construct_event refuses every event when no webhook secret is configured" do
    client = Kinko::Client.new(api_url: "http://kinko.test", secret_key: "kinko_sk_test_x", webhook_secret: nil)

    assert_raises(Kinko::Client::Error) { client.construct_event(payload: @payload, signature: kinko_signature(@payload)) }
  end

  test "create_charge posts JSON with the secret key and the Idempotency-Key" do
    stub_kinko_http(201, { id: "charge-1", code: "KNK1 AAAA" }) do |sent|
      charge = @client.create_charge(amount_cents: 4990, description: "Car", external_reference: "7",
                                     idempotency_key: "iron-cars-payment-7", success_url: "http://a.test", cancel_url: "http://b.test")

      assert_equal "charge-1", charge["id"]
      request = sent.sole
      assert_equal "/api/v1/merchant/payment_requests", request.path
      assert_equal "Bearer kinko_sk_test_x", request["Authorization"]
      assert_equal "iron-cars-payment-7", request["Idempotency-Key"]
      assert_equal 4990, JSON.parse(request.body)["amount_cents"]
    end
  end

  test "create_payout sends the net amount, the destination and the Idempotency-Key" do
    stub_kinko_http(201, { id: "payout-1", status: "paid" }) do |sent|
      @client.create_payout(destination_account_uuid: KinkoTestHelper::SELLER_KINKO_ACCOUNT, amount_cents: 2_880_000,
                            description: "Sale", external_reference: "3", idempotency_key: "iron-cars-payout-3")

      request = sent.sole
      assert_equal "/api/v1/merchant/payouts", request.path
      assert_equal "iron-cars-payout-3", request["Idempotency-Key"]
      assert_equal({ "destination_account_uuid" => KinkoTestHelper::SELLER_KINKO_ACCOUNT, "amount_cents" => 2_880_000 },
                   JSON.parse(request.body).slice("destination_account_uuid", "amount_cents"))
    end
  end

  test "an API error carries Kinko's code; a refusal is final, a 5xx can be retried" do
    stub_kinko_http(422, { error: { code: "insufficient_funds", message: "bad" } }) do
      error = assert_raises(Kinko::Client::Error) { @client.retrieve_charge("charge-1") }
      assert_equal "insufficient_funds", error.code
      assert_not error.retryable?
    end

    stub_kinko_http(503, { error: { code: "api_error" } }) do
      assert assert_raises(Kinko::Client::Error) { @client.retrieve_charge("charge-1") }.retryable?
    end
  end

  test "calls fail fast when Kinko is not configured" do
    assert_raises(Kinko::Client::Error) { Kinko::Client.new(api_url: nil, secret_key: nil).retrieve_charge("charge-1") }
  end

  private

  def stub_kinko_http(status, body)
    response = Net::HTTPResponse::CODE_TO_OBJ[status.to_s].new("1.1", status.to_s, "")
    response.instance_variable_set(:@read, true)
    response.instance_variable_set(:@body, body.to_json)

    sent = []
    http = Object.new
    http.define_singleton_method(:request) do |request|
      sent << request
      response
    end

    Net::HTTP.stub(:start, ->(*, **, &session) { session.call(http) }) { yield sent }
  end
end
