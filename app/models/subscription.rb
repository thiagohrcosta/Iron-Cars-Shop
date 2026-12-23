class Subscription < ApplicationRecord
  belongs_to :user

  enum :plan, {
    iron_cars_pro: 0,
    iron_cars_premium: 1,
    iron_cars_premium_ai: 2
  }

  enum :status, {
    inactive: 0,
    trialing: 1,
    active: 2,
    past_due: 3,
    canceled: 4,
    unpaid: 5
  }

  PLANS = [
    {
      key: "iron_cars_pro",
      title: "Iron Cars Pro",
      price: "$19/month",
      description: "For stores with up to 5 cars listed.",
      features: [ "Analytics dashboard", "Lead source insights", "Monthly performance report" ]
    },
    {
      key: "iron_cars_premium",
      title: "Iron Cars Premium",
      price: "$49/month",
      description: "For stores with more than 5 cars listed.",
      features: [ "Everything in Pro", "Advanced conversion metrics", "Pipeline and funnel tracking" ]
    },
    {
      key: "iron_cars_premium_ai",
      title: "Iron Cars Premium AI",
      price: "$69/month",
      description: "Everything from Premium + AI insights.",
      features: [ "Everything in Premium", "AI deal recommendations", "AI trend highlights" ]
    }
  ].freeze

  validates :plan, :status, presence: true

  scope :currently_active, -> { where(status: %i[active trialing]).where("current_period_end IS NULL OR current_period_end >= ?", Time.current) }

  def active_access?
    (active? || trialing?) && (current_period_end.nil? || current_period_end >= Time.current)
  end

  def plan_label
    PLANS.find { |details| details[:key] == plan }&.fetch(:title) || "Iron Cars"
  end
end
