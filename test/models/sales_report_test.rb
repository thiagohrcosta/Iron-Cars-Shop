require "test_helper"

class SalesReportTest < ActiveSupport::TestCase
  test "adds up sales, commission and what sellers received or are owed" do
    received = pay(create_accepted_negotiation, payout: :paid)
    pay(create_accepted_negotiation, payout: :failed)

    report = SalesReport.new
    assert_equal 2, report.count
    assert_equal 6_400_000, report.sold_cents
    assert_equal 640_000, report.commission_cents
    assert_equal 2_880_000, report.received_cents
    assert_equal 2_880_000, report.owed_cents

    by_seller = report.top_sellers.index_by(&:seller)
    assert_equal 2_880_000, by_seller.fetch(received.negotiation.seller).received_cents
    assert_equal [ 0, 2_880_000 ], by_seller.values.map(&:received_cents).sort
  end

  test "leaves out test mode and unpaid payments" do
    pay(create_accepted_negotiation, payout: :paid, livemode: false)
    create_accepted_negotiation.payments.create!(amount_cents: 3_200_000, livemode: true)

    report = SalesReport.new
    assert_equal [ 0, 0, 0 ], [ report.count, report.sold_cents, report.received_cents ]
    assert_empty report.top_sellers
  end

  private

  def pay(negotiation, payout:, livemode: true)
    negotiation.payments.create!(amount_cents: 3_200_000, status: :paid, paid_at: Time.current, livemode: livemode).tap do |payment|
      payment.create_payout!(amount_cents: payment.seller_amount_cents, status: payout)
    end
  end
end
