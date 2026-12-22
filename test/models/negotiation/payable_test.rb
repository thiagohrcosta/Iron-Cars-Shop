require "test_helper"

class Negotiation::PayableTest < ActiveSupport::TestCase
  setup do
    @negotiation = create_accepted_negotiation
    @urls = { success_url: "http://shop.test/ok", cancel_url: "http://shop.test/back" }
  end

  test "the buyer starts a charged payment for the agreed price" do
    with_fake_kinko do
      payment = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)

      assert payment.pending?
      assert payment.charged?
      assert_equal 3_200_000, payment.amount_cents
      assert_equal payment, @negotiation.current_payment
    end
  end

  test "starting again reuses the pending payment" do
    with_fake_kinko do |kinko|
      first = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)
      second = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)

      assert_equal first, second
      assert_equal 1, kinko.created.size
    end
  end

  test "a lapsed charge Kinko expired is replaced by a new one" do
    with_fake_kinko do |kinko|
      first = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)
      first.update!(expires_at: 1.minute.ago)
      kinko.expire(first.kinko_charge_id)

      second = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)

      assert first.reload.expired?
      assert_not_equal first, second
      assert second.charged?
    end
  end

  test "a lapsed charge Kinko says was paid is not charged twice" do
    with_fake_kinko do |kinko|
      first = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)
      first.update!(expires_at: 1.minute.ago)
      kinko.pay(first.kinko_charge_id)

      assert_raises(Negotiation::InvalidTransition) { @negotiation.start_payment!(by: @negotiation.buyer, **@urls) }
      assert first.reload.paid?
      assert @negotiation.paid?
      assert_equal 1, kinko.created.size
    end
  end

  test "only the buyer of an accepted negotiation can pay" do
    pending_negotiation = Negotiation.open!(listing: create_listing, buyer: @negotiation.buyer)

    with_fake_kinko do |kinko|
      assert_raises(Negotiation::InvalidTransition) { @negotiation.start_payment!(by: @negotiation.seller, **@urls) }
      assert_raises(Negotiation::InvalidTransition) { pending_negotiation.start_payment!(by: @negotiation.buyer, **@urls) }
      assert_empty kinko.created
    end
  end

  test "a failed Kinko call leaves a pending payment that the next attempt charges" do
    failing = Object.new
    def failing.create_charge(**) = raise(Kinko::Client::Error, "Kinko 503")

    Kinko::Client.stub(:new, failing) do
      assert_raises(Kinko::Client::Error) { @negotiation.start_payment!(by: @negotiation.buyer, **@urls) }
    end
    assert_not @negotiation.current_payment.charged?

    with_fake_kinko do
      payment = @negotiation.start_payment!(by: @negotiation.buyer, **@urls)
      assert payment.charged?
      assert_equal 1, @negotiation.payments.count
    end
  end

  private

  def create_listing
    seller = create_user
    VehicleListing.create!(vehicle: create_vehicle(seller), seller: seller, status: :published)
  end
end
