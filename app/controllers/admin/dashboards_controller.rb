class Admin::DashboardsController < ApplicationController
  include AdminOnly

  LATEST_SALES = 5

  def show
    @report = SalesReport.new
    @payments = @report.latest.limit(LATEST_SALES)
  end
end
