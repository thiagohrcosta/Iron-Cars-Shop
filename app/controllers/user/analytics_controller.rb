class User::AnalyticsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_user!

  TIME_FILTERS = {
    "30d" => 30,
    "60d" => 60,
    "90d" => 90,
    "6m" => 180,
    "12m" => 365
  }.freeze

  def show
    if current_user.can_access_analytics?
      load_analytics_data
      load_panels
      render :show
    else
      @plans = Subscription::PLANS
      render :paywall
    end
  end

  def data
    return head :forbidden unless current_user.can_access_analytics?

    load_analytics_data
    render json: {
      selected_range: @selected_range,
      time_filters: @time_filters,
      stats: @stats,
      revenue_series: @revenue_series,
      daily_sales_series: @daily_sales_series,
      lead_sources: @lead_sources
    }
  end

  private

  def require_user!
    redirect_to admin_dashboard_path if current_user.admin?
  end

  def load_panels
    @funnel = @report.funnel
    @inventory_ages = @report.inventory_ages
    @top_vehicles = @report.top_vehicles.load
    @interest = @report.interest_in(@top_vehicles)
  end

  def load_analytics_data
    @selected_range = normalize_range(params[:range])
    @report = SellerReport.new(seller: current_user, days: TIME_FILTERS.fetch(@selected_range))

    @revenue_series = @report.revenue_series
    @daily_sales_series = @report.daily_sales_series
    @stats = @report.stats
    @lead_sources = @report.lead_sources
    @time_filters = TIME_FILTERS.keys.map { |key| { key: key, label: filter_label(key), active: key == @selected_range } }
  end

  def normalize_range(raw_range)
    key = raw_range.to_s
    TIME_FILTERS.key?(key) ? key : "30d"
  end

  def filter_label(key)
    {
      "30d" => "30 days",
      "60d" => "60 days",
      "90d" => "90 days",
      "6m" => "6 months",
      "12m" => "12 months"
    }.fetch(key, key)
  end
end
