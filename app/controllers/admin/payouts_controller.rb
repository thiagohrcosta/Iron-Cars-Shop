# Sellers' payouts that haven't gone through: failed ones wait here for an admin.
class Admin::PayoutsController < ApplicationController
  include AdminOnly

  def index
    @payouts = Payout.needing_attention.includes(payment: { negotiation: [ :seller, { vehicle: { car_model: :brand } } ] })
  end
end
