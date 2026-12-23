class User::DashboardsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_user!

  def show
    @overview = SellerOverview.new(seller: current_user, month: selected_month)
    @my_listings = current_user.vehicles
      .left_outer_joins(:vehicle_listing)
      .includes(:vehicle_listing, car_model: :brand, photos_attachments: :blob)
      .where("veihcle_listings.id IS NULL OR veihcle_listings.status != ? OR veihcle_listings.expires_at >= ?", "sold", Time.current)
      .order(created_at: :desc)
      .limit(5)
  end

  private

  def selected_month
    month = Date.strptime(params[:month].to_s[/\A\d{4}-\d{2}\z/].to_s, "%Y-%m")
    month.future? ? Date.current : month
  rescue Date::Error
    Date.current
  end

  def require_user!
    redirect_to admin_dashboard_path if current_user.admin?
  end
end
