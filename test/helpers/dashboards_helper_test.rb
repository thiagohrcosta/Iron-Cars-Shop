require "test_helper"

class DashboardsHelperTest < ActionView::TestCase
  test "sums a long daily series into at most 31 points without losing any day" do
    series = (Date.new(2026, 1, 1)..Date.new(2026, 12, 31)).map { |date| { date: date.iso8601, value: 1 } }
    buckets = chart_buckets(series)

    assert_operator buckets.size, :<=, 31
    assert_equal 365, buckets.sum { |bucket| bucket[:value] }
    assert_equal "Jan 1 – Jan 12", buckets.first[:title]
    assert_includes 5..7, buckets.pluck(:label).compact.size
  end

  test "rounds the chart ceiling up to 1, 2 or 5 times a power of ten" do
    assert_equal [ 200_000, 50, 1_000 ], [ chart_ceiling([ 148_200, 3 ]), chart_ceiling([ 21 ]), chart_ceiling([ 0 ]) ]
  end
end
