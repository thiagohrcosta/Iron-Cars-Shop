# A seller's dashboard numbers, aggregated in the database.
# A sale is dated by when the deal closed (sold_at) and counted at what it closed
# for (sold_price_cents), never by the SOLD badge's expiry or the asking price.
class SellerReport
  TOP_VEHICLES_LIMIT = 5
  SOURCE_NAMES = {
    nil => "Marketplace", "agent_lead" => "AI assistant", "iron_cars_website" => "Website",
    "facebook_ads" => "Facebook Ads", "referral" => "Referral"
  }.freeze

  attr_reader :seller, :days

  def initialize(seller:, days:)
    @seller = seller
    @days = days
  end

  def revenue_series
    @revenue_series ||= dates.map { |date| { date: date.iso8601, value: revenue_by_day.fetch(date, 0) / 100.0 } }
  end

  def daily_sales_series
    @daily_sales_series ||= dates.map { |date| { date: date.iso8601, value: sales_by_day.fetch(date, 0) } }
  end

  def stats
    {
      total_cars: seller.vehicles.count,
      published_cars: published_listings.count,
      sold_cars: sales.where(sold_at: Time.current.beginning_of_month..).count,
      total_views: published_listings.sum(:views_count),
      avg_ticket: (average_deal_cents / 100).round(2),
      revenue_today: revenue_cents_since(Time.current.beginning_of_day) / 100.0,
      revenue_last_30_days: revenue_cents_since(30.days.ago.beginning_of_day) / 100.0,
      selected_range_revenue: revenue_series.sum { |point| point[:value] },
      selected_range_sales: daily_sales_series.sum { |point| point[:value] },
      conversion_rate: conversion_rate
    }
  end

  def top_vehicles
    seller.vehicles
      .left_joins(:vehicle_listing)
      .includes(:vehicle_listing, car_model: :brand)
      .order(VehicleListing.arel_table[:views_count].desc.nulls_last)
      .limit(TOP_VEHICLES_LIMIT)
  end

  def funnel
    SalesFunnel.new(negotiations_in_period).stages
  end

  # Where the period's leads came from, most common first. A buyer who opened
  # the negotiation from the listing has no Lead behind it.
  def lead_sources
    counts = negotiations_in_period.left_joins(:lead).group("leads.source").count

    counts.map { |source, count| { name: SOURCE_NAMES.fetch(source), count: count, percent: (count * 100.0 / counts.values.sum).round } }
      .sort_by { |source| -source[:count] }
  end

  # Leads and offers per vehicle, keyed by vehicle id.
  def interest_in(vehicles)
    negotiations = seller.negotiations_as_seller.where(vehicle: vehicles)
    offers = NegotiationMessage.offers.joins(:negotiation).merge(negotiations).group("negotiations.vehicle_id").count
    leads = negotiations.group(:vehicle_id).count

    vehicles.to_h { |vehicle| [ vehicle.id, { leads: leads.fetch(vehicle.id, 0), offers: offers.fetch(vehicle.id, 0) } ] }
  end

  # How long the cars on the marketplace have been waiting for a buyer.
  def inventory_ages
    {
      "Up to 7 days" => published_listings.where(published_at: 7.days.ago..).count,
      "8 to 30 days" => published_listings.where(published_at: 30.days.ago...7.days.ago).count,
      "Over 30 days" => published_listings.where(published_at: ...30.days.ago).count
    }
  end

  private

  def negotiations_in_period
    seller.negotiations_as_seller.where(created_at: dates.first.beginning_of_day..)
  end

  def dates
    @dates ||= (days.days.ago.to_date..Date.current).to_a
  end

  def listings
    VehicleListing.where(seller: seller)
  end

  def published_listings
    listings.published
  end

  def sales
    listings.sold
  end

  def revenue_cents_since(time)
    sales.where(sold_at: time..).sum(:sold_price_cents)
  end

  def average_deal_cents
    count = sales.count
    count.positive? ? sales.sum(:sold_price_cents) / count.to_f : 0
  end

  # Accepted negotiations only: a car sold outside the platform has no negotiation to convert.
  def conversion_rate
    total = negotiations_in_period.count
    total.positive? ? (negotiations_in_period.accepted.count * 100.0 / total).round(1) : 0.0
  end

  def revenue_by_day
    @revenue_by_day ||= sales_in_period.sum(:sold_price_cents)
  end

  def sales_by_day
    @sales_by_day ||= sales_in_period.count
  end

  def sales_in_period
    sales.where(sold_at: dates.first.beginning_of_day..).group(local_sale_date)
  end

  # Group by the sale's calendar day in the app's time zone, not the database's (UTC).
  def local_sale_date
    Arel.sql(ActiveRecord::Base.sanitize_sql_array(
      [ "DATE(sold_at AT TIME ZONE 'UTC' AT TIME ZONE ?)", Time.zone.tzinfo.identifier ]
    ))
  end
end
