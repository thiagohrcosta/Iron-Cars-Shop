require "test_helper"

class User::VehiclesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @seller = create_user("listings-seller@example.com", "Lee Seller")
    @vehicle = create_vehicle(@seller)
    sign_in @seller
  end

  test "searches the seller's vehicles by VIN and by brand with the year" do
    [ @vehicle.vin, "#{@vehicle.year} #{@vehicle.car_model.brand.name}" ].each do |query|
      get user_vehicles_path(q: query)
      assert_select "p", /#{@vehicle.vin}/
    end
  end

  test "treats wildcards as text and says when nothing matches" do
    get user_vehicles_path(q: "%")
    assert_response :success
    assert_select "p", /No vehicle matches/
  end

  test "saves a new vehicle, and shows the errors with the brand and model still chosen" do
    model = @vehicle.car_model
    valid = { vin: "12345678901234567", car_model_id: model.id, year: 2024, mileage: 10, condition: "used", title_status: "clean", currency: "usd", price: 30_000 }

    post user_vehicles_path, params: { vehicle: valid.merge(vin: "123") }
    assert_response :unprocessable_entity
    assert_select ".vehicle-form__errors li", /17 digits/
    assert_select "#vehicle_brand option[selected]", model.brand.name
    assert_select "#vehicle_car_model_id option[selected]", model.name

    assert_difference -> { @seller.vehicles.count }, 1 do
      post user_vehicles_path, params: { vehicle: valid }
    end
    assert_redirected_to user_dashboard_path
  end
end
