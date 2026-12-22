require "test_helper"

class PaymentTest < ActiveSupport::TestCase
  setup do
    @negotiation = create_accepted_negotiation
    @payment = @negotiation.payments.create!(amount_cents: 3_200_000)
    @kinko = KinkoTestHelper::FakeKinko.new
  end

  test "splits the amount into the 10% platform fee and the seller's share" do
    assert_equal 320_000, @payment.platform_fee_cents
    assert_equal 2_880_000, @payment.seller_amount_cents
  end

  test "rounds the fee to the cent and gives the rest to the seller" do
    payment = Payment.new(negotiation: @negotiation, amount_cents: 999).tap(&:validate)

    assert_equal 100, payment.platform_fee_cents
    assert_equal 899, payment.seller_amount_cents
  end

  test "request_charge! creates one idempotent Kinko charge and keeps its code and checkout" do
    @payment.request_charge!(success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back", kinko: @kinko)

    sent = @kinko.created.sole
    assert_equal 3_200_000, sent[:amount_cents]
    assert_equal @payment.id.to_s, sent[:external_reference]
    assert_equal "iron-cars-payment-#{@payment.id}", sent[:idempotency_key]
    assert_match @negotiation.vehicle.full_name, sent[:description]
    assert @payment.charged?
    assert_equal "http://kinko.test/pay/charge-iron-cars-payment-#{@payment.id}", @payment.kinko_checkout_url
    assert_predicate @payment.kinko_code, :present?
    assert_not @payment.livemode?

    @payment.request_charge!(success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back", kinko: @kinko)
    assert_equal 1, @kinko.created.size
  end

  test "sync_with_kinko! marks a paid charge paid, once" do
    charge = charge_for(@payment)
    @kinko.pay(@payment.kinko_charge_id, at: Time.zone.parse("2026-12-20 10:00"))

    assert @payment.sync_with_kinko!(charge)
    assert @payment.paid?
    assert_equal Time.zone.parse("2026-12-20 10:00"), @payment.paid_at
    assert_not @payment.sync_with_kinko!(charge), "a repeated delivery changes nothing"
  end

  test "sync_with_kinko! records expired and canceled charges" do
    charge = charge_for(@payment)
    @kinko.expire(@payment.kinko_charge_id)

    assert @payment.sync_with_kinko!(charge)
    assert @payment.expired?
  end

  test "sync_with_kinko! ignores another charge and statuses it doesn't know" do
    charge = charge_for(@payment)

    assert_not @payment.sync_with_kinko!(charge.merge("id" => "someone-else", "status" => "paid"))
    assert_not @payment.sync_with_kinko!(charge.merge("status" => "pending"))
    assert @payment.reload.pending?
  end

  test "refresh_from_kinko! asks Kinko for the charge" do
    charge_for(@payment)
    @kinko.pay(@payment.kinko_charge_id)

    assert @payment.refresh_from_kinko!(kinko: @kinko)
    assert @payment.paid?
  end

  test "a pending charge past its expiry is lapsed" do
    charge_for(@payment)
    @payment.update!(expires_at: 1.minute.ago)

    assert @payment.lapsed?
  end

  test "only http(s) checkout URLs are kept" do
    @payment.kinko_checkout_url = "javascript:alert(1)"

    assert_not @payment.valid?
  end

  private

  def charge_for(payment)
    payment.request_charge!(success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back", kinko: @kinko)
    @kinko.retrieve_charge(payment.kinko_charge_id)
  end
end
