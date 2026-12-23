class PagesController < ApplicationController
  def home
    @featured_vehicles = Vehicle
      .includes(car_model: :brand, photos_attachments: :blob)
      .order(created_at: :desc)
      .limit(3)

    @brands = Brand.includes(:car_models).order(:name)

    @category_cards = [
      { name: "SUV", image: "suv", body_type: "suv", count: 52_300 },
      { name: "Sedan", image: "sedan", body_type: "sedan", count: 43_900 },
      { name: "Pickup", image: "pickup", body_type: "truck", count: 30_100 },
      { name: "Sports", image: "sports", body_type: "sports", count: 18_900 },
      { name: "Electric", image: "electric", body_type: "electric", count: 12_500 }
    ]
  end

  def crm
    @plans = Subscription::PLANS
  end
end
