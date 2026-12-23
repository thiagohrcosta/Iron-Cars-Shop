require "test_helper"

class PayoutTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @kinko = KinkoTestHelper::FakeKinko.new
    @negotiation = create_accepted_negotiation
    @payment = with_fake_kinko(@kinko) do
      @negotiation.start_payment!(by: @negotiation.buyer, success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back")
    end
    @kinko.pay(@payment.kinko_charge_id)
  end

  test "a paid payment creates one payout of the seller's share and sends it after commit" do
    assert_enqueued_with(job: PayoutTransferJob) { pay! }

    payout = @payment.payout
    assert payout.pending?
    assert_equal 2_880_000, payout.amount_cents
    assert_equal KinkoTestHelper::SELLER_KINKO_ACCOUNT, payout.destination_account_uuid

    assert_no_enqueued_jobs { pay! }
    assert_equal 1, Payout.where(payment: @payment).count
  end

  test "a stale copy of the payment settling after another process did creates no second payout" do
    stale = Payment.find(@payment.id)
    pay!

    assert_not stale.sync_with_kinko!(@kinko.retrieve_charge(@payment.kinko_charge_id))
    assert_equal 1, Payout.where(payment: @payment).count
  end

  test "transfer! pays the seller the net amount once, with an idempotency key" do
    payout = pay!.payout

    payout.transfer!(kinko: @kinko)
    payout.transfer!(kinko: @kinko)

    sent = @kinko.payouts.sole
    assert_equal 2_880_000, sent[:amount_cents]
    assert_equal KinkoTestHelper::SELLER_KINKO_ACCOUNT, sent[:destination_account_uuid]
    assert_equal "iron-cars-payout-#{payout.id}", sent[:idempotency_key]
    assert_equal payout.id.to_s, sent[:external_reference]
    assert payout.paid?
    assert_equal "payout-iron-cars-payout-#{payout.id}", payout.kinko_payout_id
  end

  test "a refusal is recorded; a retry after the fix sends the same payout again" do
    payout = pay!.payout
    @kinko.refuse_payouts_with("insufficient_funds")

    payout.transfer!(kinko: @kinko)
    assert payout.failed?
    assert_equal "insufficient_funds", payout.failure_code

    @kinko.accept_payouts
    assert_enqueued_with(job: PayoutTransferJob) { payout.retry! }
    payout.transfer!(kinko: @kinko)

    assert payout.paid?
    assert_equal 1, @kinko.payouts.map { _1[:idempotency_key] }.uniq.size
    assert_equal [ KinkoTestHelper::SELLER_KINKO_ACCOUNT ], @kinko.payouts.map { _1[:destination_account_uuid] }.uniq
  end

  test "a timeout or a Kinko 5xx raises for the job to retry, and the payout stays pending" do
    payout = pay!.payout
    @kinko.refuse_payouts_with("api_error", http_status: 503)

    assert_raises(Kinko::Client::Error) { payout.transfer!(kinko: @kinko) }
    assert payout.reload.pending?
  end

  test "a seller without a Kinko account is paid once they add one and an admin retries" do
    payout = pay!.payout
    payout.update!(destination_account_uuid: nil)

    payout.transfer!(kinko: @kinko)
    assert_equal "seller_account_missing", payout.failure_code
    assert_empty @kinko.payouts

    new_account = "6f1c7a52-2b0e-4d8e-9a31-5c4b2d7e8f90"
    @negotiation.seller.update!(kinko_account_uuid: new_account)
    payout.reload.retry! # the admin's retry runs in a fresh request
    payout.transfer!(kinko: @kinko)

    assert payout.paid?
    assert_equal new_account, @kinko.payouts.sole[:destination_account_uuid]
  end

  test "only failed payouts can be retried" do
    assert_raises(ArgumentError) { pay!.payout.retry! }
  end

  test "a refund before the payout holds it back" do
    payout = pay!.payout
    @kinko.refund(@payment.kinko_charge_id, 3_200_000)

    assert @payment.sync_with_kinko!(@kinko.retrieve_charge(@payment.kinko_charge_id))
    assert_equal 3_200_000, @payment.amount_refunded_cents
    assert payout.reload.canceled?

    payout.transfer!(kinko: @kinko)
    assert_empty @kinko.payouts
  end

  test "a refund after the payout is recorded and leaves the payout paid" do
    payout = pay!.payout
    payout.transfer!(kinko: @kinko)
    @kinko.refund(@payment.kinko_charge_id, 1_000)

    @payment.sync_with_kinko!(@kinko.retrieve_charge(@payment.kinko_charge_id))

    assert_equal 1_000, @payment.amount_refunded_cents
    assert payout.reload.paid?
  end

  test "a payout.paid webhook settles a payout whose response was lost" do
    payout = pay!.payout
    kinko_payout = @kinko.create_payout(destination_account_uuid: payout.destination_account_uuid, amount_cents: payout.amount_cents,
                                        description: "x", external_reference: payout.id.to_s, idempotency_key: "iron-cars-payout-#{payout.id}")

    assert payout.sync_with_kinko!(kinko_payout)
    assert payout.paid?
    assert_not payout.sync_with_kinko!(kinko_payout.merge("external_reference" => "999"))
  end

  test "reconciliation settles a payment whose webhook never came and resends stalled payouts" do
    with_fake_kinko(@kinko) { Payment.reconcile_with_kinko }
    assert @payment.reload.paid?

    @payment.payout.update_columns(updated_at: 1.hour.ago)
    assert_enqueued_with(job: PayoutTransferJob, args: [ @payment.payout ]) do
      with_fake_kinko(@kinko) { KinkoReconciliationJob.perform_now }
    end
  end

  private

  def pay!
    @payment.sync_with_kinko!(@kinko.retrieve_charge(@payment.kinko_charge_id))
    @payment.reload
  end
end
