# What a seller sees on the dashboard for one month, next to the months before it.
class SellerOverview
  TREND_MONTHS = 6
  RECENT_LEADS = 5

  Goal = Data.define(:label, :current, :target, :money) do
    def reached? = current >= target
    def progress = [ current / target.to_f, 1.0 ].min
  end

  attr_reader :seller, :month

  def self.months_until(month)
    (0...TREND_MONTHS).map { |ago| month.beginning_of_month.prev_month(ago) }.reverse
  end

  def initialize(seller:, month: Date.current)
    @seller = seller
    @month = month.beginning_of_month
  end

  def months
    @months ||= self.class.months_until(month)
  end

  # Revenue in dollars, leads, new listings and conversion rate, keyed by month.
  def revenue
    @revenue ||= by_month(sales) { |rows| rows.sum { |_, cents| cents.to_i } / 100.0 }
  end

  def leads
    @leads ||= by_month(negotiations, &:size)
  end

  def new_listings
    @new_listings ||= by_month(publications, &:size)
  end

  def closed_deals
    @closed_deals ||= by_month(sales, &:size)
  end

  def conversion
    @conversion ||= by_month(negotiations) do |rows|
      rows.empty? ? 0.0 : (rows.count { |_, status| status == "accepted" } * 100.0 / rows.size).round(1)
    end
  end

  # Percentage change against the previous month; nil when there is nothing to compare with.
  def change(series)
    previous, current = series.values.last(2)
    ((current - previous) * 100.0 / previous).round(1) if previous.positive?
  end

  def active_listings
    @active_listings ||= listings.published.count
  end

  # Each stage includes every deal that went further, so the funnel only narrows.
  def funnel
    @funnel ||= begin
      cohort = seller.negotiations_as_seller.where(created_at: month.in_time_zone.all_month)
      messages = NegotiationMessage.where(negotiation: cohort)
      paid = Payment.paid.where(negotiation: cohort).distinct.pluck(:negotiation_id)
      accepted = paid | cohort.accepted.ids
      offered = accepted | messages.where("content LIKE ?", "#{Negotiation::OFFER_MESSAGE_PREFIX}%").distinct.pluck(:negotiation_id)
      talking = offered | messages.where("user_id IS DISTINCT FROM ?", seller.id).distinct.pluck(:negotiation_id)

      { "Leads" => cohort.count, "In conversation" => talking.size, "Offer made" => offered.size,
        "Accepted" => accepted.size, "Paid" => paid.size }
    end
  end

  # The goal is simple: beat last month.
  def goals
    [
      goal("in sales", revenue, money: true),
      goal("closed deals", closed_deals),
      goal("new leads", leads),
      goal("new listings", new_listings)
    ]
  end

  def goals_progress
    (goals.sum(&:progress) * 100 / goals.size).round
  end

  def payouts_received_cents
    payouts.paid.where(paid_at: month.in_time_zone.all_month).sum(:amount_cents)
  end

  def payouts_pending_cents
    payouts.pending.sum(:amount_cents)
  end

  def recent_leads
    seller.negotiations_as_seller
      .includes(:buyer, :lead, :payments, :negotiation_messages, vehicle: { car_model: :brand })
      .order(updated_at: :desc)
      .limit(RECENT_LEADS)
  end

  private

  def goal(label, series, money: false)
    previous, current = series.values.last(2)
    Goal.new(label: label, current: current, target: [ previous, 1 ].max, money: money)
  end

  def by_month(rows)
    grouped = rows.group_by { |time, _| time.in_time_zone.to_date.beginning_of_month }
    months.index_with { |date| yield grouped.fetch(date, []) }
  end

  def period
    months.first.in_time_zone..month.in_time_zone.end_of_month
  end

  def sales
    @sales ||= listings.sold.where(sold_at: period).pluck(:sold_at, :sold_price_cents)
  end

  def negotiations
    @negotiations ||= seller.negotiations_as_seller.where(created_at: period).pluck(:created_at, :status)
  end

  def publications
    @publications ||= listings.where(published_at: period).pluck(:published_at, :id)
  end

  def payouts
    Payout.joins(payment: :negotiation).where(negotiations: { seller_id: seller.id })
  end

  def listings
    VehicleListing.where(seller: seller)
  end
end
