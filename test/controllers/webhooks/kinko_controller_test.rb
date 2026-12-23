require "test_helper"

class Webhooks::KinkoControllerTest < ActionDispatch::IntegrationTest
  setup do
    @kinko = KinkoTestHelper::FakeKinko.new
    @negotiation = create_accepted_negotiation
    @payment = with_fake_kinko(@kinko) do
      @negotiation.start_payment!(by: @negotiation.buyer, success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back")
    end
  end

  test "a signed payment_request.paid marks the payment paid" do
    @kinko.pay(@payment.kinko_charge_id)

    deliver event("payment_request.paid")

    assert_response :ok
    assert @payment.reload.paid?
  end

  test "a repeated delivery is acknowledged and changes nothing" do
    @kinko.pay(@payment.kinko_charge_id)
    body = event("payment_request.paid")

    2.times { deliver body }

    assert_response :ok
    assert @payment.reload.paid?
  end

  test "payment_request.expired expires the payment" do
    @kinko.expire(@payment.kinko_charge_id)

    deliver event("payment_request.expired")

    assert @payment.reload.expired?
  end

  test "a bad signature is rejected and moves no money" do
    @kinko.pay(@payment.kinko_charge_id)

    deliver event("payment_request.paid"), signature: "t=#{Time.current.to_i},v1=forged"

    assert_response :bad_request
    assert @payment.reload.pending?
  end

  test "payment_request.refunded before the payout holds the payout back" do
    @kinko.pay(@payment.kinko_charge_id)
    deliver event("payment_request.paid")
    @kinko.refund(@payment.kinko_charge_id, 3_200_000)

    deliver event("payment_request.refunded")

    assert_response :ok
    assert @payment.reload.payout.canceled?
  end

  test "payout.paid settles the seller's payout" do
    @kinko.pay(@payment.kinko_charge_id)
    deliver event("payment_request.paid")
    payout = @payment.reload.payout
    data = @kinko.create_payout(destination_account_uuid: payout.destination_account_uuid, amount_cents: payout.amount_cents,
                                description: "x", external_reference: payout.id.to_s, idempotency_key: "iron-cars-payout-#{payout.id}")

    deliver({ id: "evt_p", object: "event", type: "payout.paid", data: data }.to_json)

    assert_response :ok
    assert payout.reload.paid?
  end

  test "an event for a charge we don't know is acknowledged" do
    deliver({ id: "evt_x", type: "payment_request.paid", data: { id: "unknown", status: "paid" } }.to_json)

    assert_response :ok
  end

  private

  def event(type)
    { id: "evt_#{SecureRandom.hex(4)}", object: "event", type: type, data: @kinko.retrieve_charge(@payment.kinko_charge_id) }.to_json
  end

  def deliver(body, signature: kinko_signature(body))
    Kinko::Client.stub(:new, kinko_webhook_client) do
      post webhooks_kinko_url, params: body, headers: { "Content-Type" => "application/json", "Kinko-Signature" => signature }
    end
  end
end
