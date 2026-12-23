require "test_helper"

class SellerOverviewTest < ActiveSupport::TestCase
  setup do
    travel_to Time.zone.parse("2026-11-20 12:00")
    @seller = create_user("overview-seller@example.com", "Olivia Seller")
    @buyer = create_user("overview-buyer@example.com", "Ben Buyer")
    @overview = SellerOverview.new(seller: @seller)
  end

  test "covers six months ending in the selected one" do
    assert_equal [ Date.new(2026, 6), Date.new(2026, 11) ], @overview.months.values_at(0, -1)
    assert_equal 6, @overview.months.size
  end

  test "sums revenue by the month each deal closed and compares with the month before" do
    publish.mark_sold!(at: 1.month.ago, price_cents: 2_000_000)
    publish.mark_sold!(at: 2.days.ago, price_cents: 3_000_000)
    publish(seller: @buyer).mark_sold!(at: 2.days.ago, price_cents: 9_000_000)

    assert_equal [ 20_000.0, 30_000.0 ], @overview.revenue.values.last(2)
    assert_equal 50.0, @overview.change(@overview.revenue)
  end

  test "has no change to show when the month before was empty" do
    assert_nil @overview.change(@overview.leads)
  end

  test "narrows the funnel at every stage" do
    open_negotiation
    open_negotiation.negotiation_messages.create!(user: @buyer, content: "Is it still available?")
    open_negotiation.submit_offer!(by: @buyer, price_cents: 1_500_000)
    open_negotiation.tap { |deal| deal.submit_offer!(by: @buyer, price_cents: 1_800_000) }.accept!(by: @seller)

    assert_equal({ "Leads" => 4, "In conversation" => 3, "Offer made" => 2, "Accepted" => 1, "Paid" => 0 }, @overview.funnel)
    assert_equal 25.0, @overview.conversion.values.last
  end

  test "sets the goals at last month's results" do
    publish.mark_sold!(at: 1.month.ago, price_cents: 4_000_000)
    publish.mark_sold!(at: 1.day.ago, price_cents: 1_000_000)

    sales, deals = @overview.goals
    assert_equal [ 40_000.0, 10_000.0, false ], [ sales.target, sales.current, sales.reached? ]
    assert_predicate deals, :reached?
  end

  test "starts at zero for a seller without any activity" do
    assert_equal 0, @overview.goals_progress
    assert_equal [ 0 ], @overview.funnel.values.uniq
    assert_equal 0.0, @overview.conversion.values.last
  end

  test "adds up the Kinko payouts received this month and the ones on the way" do
    negotiation = create_accepted_negotiation
    payment = negotiation.payments.create!(amount_cents: 3_200_000, status: :paid, paid_at: Time.current)
    payout = payment.create_payout!(amount_cents: payment.seller_amount_cents, destination_account_uuid: negotiation.seller.kinko_account_uuid)
    overview = SellerOverview.new(seller: negotiation.seller)

    assert_equal [ 0, 2_880_000 ], [ overview.payouts_received_cents, overview.payouts_pending_cents ]

    payout.update!(status: :paid, paid_at: Time.current)
    assert_equal [ 2_880_000, 0 ], [ overview.payouts_received_cents, overview.payouts_pending_cents ]
    assert_equal 0, @overview.payouts_received_cents
  end

  private

  def publish(seller: @seller)
    VehicleListing.create!(vehicle: create_vehicle(seller), seller: seller, status: :published, published_at: Time.current)
  end

  def open_negotiation
    Negotiation.open!(listing: publish, buyer: @buyer)
  end
end
