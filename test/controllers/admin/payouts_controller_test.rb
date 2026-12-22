require "test_helper"

class Admin::PayoutsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  setup do
    kinko = KinkoTestHelper::FakeKinko.new
    negotiation = create_accepted_negotiation
    payment = with_fake_kinko(kinko) do
      negotiation.start_payment!(by: negotiation.buyer, success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back")
    end
    kinko.pay(payment.kinko_charge_id)
    payment.sync_with_kinko!(kinko.retrieve_charge(payment.kinko_charge_id))
    @payout = payment.reload.payout
    @payout.update!(status: :failed, failure_code: "insufficient_funds")
  end

  test "admins see failed payouts with the reason and retry them" do
    sign_in create_user(role: :admin)

    get admin_payouts_url
    assert_select "##{ActionView::RecordIdentifier.dom_id(@payout)}", text: /balance is too low/

    assert_enqueued_with(job: PayoutTransferJob) { post admin_payout_retry_url(@payout) }
    assert_redirected_to admin_payouts_url
    assert @payout.reload.pending?
  end

  test "other users can't see or retry payouts" do
    sign_in @payout.payment.negotiation.seller

    get admin_payouts_url
    assert_redirected_to user_dashboard_url

    post admin_payout_retry_url(@payout)
    assert_redirected_to user_dashboard_url
    assert @payout.reload.failed?
  end
end
