require "test_helper"

class User::Negotiations::PaymentsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  setup do
    @negotiation = create_accepted_negotiation
    @kinko = KinkoTestHelper::FakeKinko.new
  end

  test "the buyer sees Pay with Kinko once the offer is accepted, the seller sees the fee" do
    sign_in @negotiation.buyer
    get user_negotiation_url(@negotiation)
    assert_select ".payment-panel button", text: "Pay with Kinko"

    sign_in @negotiation.seller
    get user_negotiation_url(@negotiation)
    assert_select ".payment-panel", text: /Awaiting payment.*You receive\s+\$28,800\.00.*10% platform fee/m
    assert_select ".payment-panel button", count: 0
  end

  test "the buyer pays: a Kinko charge with a code, QR code and checkout link" do
    sign_in @negotiation.buyer

    with_fake_kinko(@kinko) do
      post user_negotiation_payment_url(@negotiation)
      assert_redirected_to user_negotiation_payment_url(@negotiation)

      follow_redirect!
    end

    payment = @negotiation.current_payment
    assert_response :ok
    assert_equal user_negotiation_payment_url(@negotiation), @kinko.created.sole[:success_url]
    assert_select ".payment-amount", "$32,000.00"
    assert_select ".payment-code code", payment.kinko_code
    assert_select ".payment-qr img[src=?]", @kinko.qr_code_url(payment.kinko_code)
    assert_select "a.payment-checkout-btn[href=?]", payment.kinko_checkout_url
  end

  test "coming back from Kinko's checkout confirms the payment with Kinko" do
    payment = start_payment
    @kinko.pay(payment.kinko_charge_id)
    sign_in @negotiation.buyer

    with_fake_kinko(@kinko) { get user_negotiation_payment_url(@negotiation, payment_request: payment.kinko_charge_id) }

    assert payment.reload.paid?
    assert_select ".payment-state.success", text: /Payment received/
  end

  test "the success redirect alone never marks a payment paid" do
    payment = start_payment
    sign_in @negotiation.buyer

    with_fake_kinko(@kinko) { get user_negotiation_payment_url(@negotiation, payment_request: payment.kinko_charge_id) }

    assert payment.reload.pending?
  end

  test "the seller sees the payout once the buyer has paid" do
    payment = start_payment
    @kinko.pay(payment.kinko_charge_id)
    with_fake_kinko(@kinko) { perform_enqueued_jobs { payment.refresh_from_kinko!(kinko: @kinko) } }

    sign_in @negotiation.seller
    get user_negotiation_url(@negotiation)

    assert_select ".payout-status-note.payout-paid",
                  text: /Payout sent: \$28,800\.00 to your Kinko account, after the 10% platform fee \(\$3,200\.00\)/
  end

  test "Pay with Kinko waits for the seller's Kinko account" do
    @negotiation.seller.update_column(:kinko_account_uuid, nil)

    sign_in @negotiation.buyer
    get user_negotiation_url(@negotiation)
    assert_select ".payment-panel", text: /Kinko payment not available yet/
    assert_select ".payment-panel button", count: 0

    sign_in @negotiation.seller
    get user_negotiation_url(@negotiation)
    assert_select ".payment-panel a[href=?]", edit_user_kinko_account_path, text: "Add my Kinko account"
  end

  test "the seller cannot create a charge" do
    sign_in @negotiation.seller

    with_fake_kinko(@kinko) { post user_negotiation_payment_url(@negotiation) }

    assert_redirected_to user_negotiation_url(@negotiation)
    assert_equal "Only the buyer can pay for an accepted offer.", flash[:alert]
    assert_empty @kinko.created
  end

  test "Kinko being down sends the buyer back with a message" do
    failing = Object.new
    def failing.create_charge(**) = raise(Kinko::Client::Error, "Kinko 503")
    sign_in @negotiation.buyer

    Kinko::Client.stub(:new, failing) { post user_negotiation_payment_url(@negotiation) }

    assert_redirected_to user_negotiation_url(@negotiation)
    assert_match "Kinko is unavailable", flash[:alert]
  end

  test "non-participants get 404" do
    start_payment
    outsider = create_user

    sign_in outsider
    get user_negotiation_payment_url(@negotiation)
    assert_response :not_found

    sign_in outsider # a request that ends in 404 does not persist the test sign-in
    post user_negotiation_payment_url(@negotiation)
    assert_response :not_found
  end

  private

  def start_payment
    with_fake_kinko(@kinko) do
      @negotiation.start_payment!(by: @negotiation.buyer, success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back")
    end
  end
end
