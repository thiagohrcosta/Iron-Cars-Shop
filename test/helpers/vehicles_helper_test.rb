require "test_helper"

class VehiclesHelperTest < ActionView::TestCase
  test "placeholder matches the body type and falls back to a coupe" do
    assert_equal "home/category-pickup.webp", vehicle_placeholder(vehicle_of(:truck))
    assert_equal "vehicles/coupe.webp", vehicle_placeholder(vehicle_of(:coupe))
    assert_equal "vehicles/coupe.webp", vehicle_placeholder(nil)
  end

  test "every placeholder is an asset we ship" do
    [ *VehiclesHelper::PLACEHOLDERS.values, "vehicles/coupe.webp" ].uniq.each do |path|
      assert Rails.root.join("app/assets/images", path).exist?, "#{path} is missing"
    end
  end

  test "cover describes the vehicle" do
    vehicle = vehicle_of(:suv)

    assert_includes vehicle_cover(vehicle, loading: "lazy"), %(alt="#{vehicle.full_name}")
  end

  private

  def vehicle_of(body_type)
    Vehicle.new(year: 2024, car_model: CarModel.new(name: "M4", body_type: body_type, brand: Brand.new(name: "BMW")))
  end
end
