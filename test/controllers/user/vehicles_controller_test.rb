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
end
