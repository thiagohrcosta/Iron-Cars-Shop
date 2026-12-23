class Admin::Payouts::RetriesController < ApplicationController
  include AdminOnly

  def create
    payout = Payout.failed.find(params[:payout_id])
    payout.retry!
    redirect_to admin_payouts_path, notice: "Payout ##{payout.id} was sent to Kinko again."
  end
end
