class Admin::SalesController < ApplicationController
  include AdminOnly

  PER_PAGE = 25

  def index
    @report = SalesReport.new
    @pages = [ (@report.count / PER_PAGE.to_f).ceil, 1 ].max
    @page = params[:page].to_i.clamp(1, @pages)
    @payments = @report.latest.offset((@page - 1) * PER_PAGE).limit(PER_PAGE)
  end
end
