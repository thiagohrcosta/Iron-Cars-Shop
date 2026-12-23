require "test_helper"

class SubscriptionTest < ActiveSupport::TestCase
  test "every plan on sale matches a plan a subscription can have" do
    assert_equal Subscription.plans.keys, Subscription::PLANS.pluck(:key)
  end

  test "plan label is the title of the plan" do
    assert_equal "Iron Cars Premium AI", Subscription.new(plan: :iron_cars_premium_ai).plan_label
    assert_equal "Iron Cars", Subscription.new(plan: nil).plan_label
  end
end
