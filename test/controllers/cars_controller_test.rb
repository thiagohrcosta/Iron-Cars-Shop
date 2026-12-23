require "test_helper"

class CarsControllerTest < ActionDispatch::IntegrationTest
  test "index filters by car model and keeps the filter in the sidebar form" do
    seller = create_user
    wanted, other = 2.times.map { publish(create_vehicle(seller)) }

    get cars_path(car_model_id: wanted.car_model_id)

    assert_response :success
    assert_select ".cards-grid h3", wanted.full_name
    assert_select ".cards-grid h3", text: other.full_name, count: 0
    assert_select "form.filter-form input[type=hidden][name=car_model_id][value=?]", wanted.car_model_id.to_s
  end

  test "index ignores the blank filters the home search sends" do
    vehicle = publish(create_vehicle(create_user))

    get cars_path(brand_id: "", car_model_id: "", min_year: "", max_price: "", location: "")

    assert_select ".cards-grid h3", vehicle.full_name
  end

  test "show renders a vehicle without photos" do
    vehicle = publish(create_vehicle(create_user))

    get car_path(vehicle)

    assert_response :success
    assert_select ".gallery-cover img[src*=?]", "vehicles/coupe"
  end

  private

  def publish(vehicle)
    VehicleListing.create!(vehicle: vehicle, seller: vehicle.user, status: "published")
    vehicle
  end
end
