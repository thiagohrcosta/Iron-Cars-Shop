require "application_system_test_case"

class AddVehicleTest < ApplicationSystemTestCase
  test "seller fills the form, sees the preview and saves the vehicle" do
    seller = create_user("add-vehicle@example.com")
    model = create_car_model(seller)

    visit new_user_session_path
    fill_in "user[email]", with: seller.email
    fill_in "user[password]", with: "Password123!"
    find("form [type=submit]").click
    assert_no_current_path new_user_session_path

    visit new_user_vehicle_path
    fill_in "VIN", with: "12345678901234567"
    assert_text "Looks good"
    select model.brand.name, from: "Brand"
    select model.name, from: "Model"
    fill_in "Mileage", with: "25000"
    fill_in "Asking price", with: "48900"
    attach_file "vehicle[photos][]", Rails.root.join("app/assets/images/vehicles/coupe.webp"), make_visible: { opacity: 1 }

    within ".vehicle-preview" do
      assert_text "#{model.brand.name} #{model.name}"
      assert_text "$48,900"
      assert_text "25,000 miles"
      assert_selector "img[src^=blob]"
      click_button "Save vehicle"
    end

    assert_current_path user_dashboard_path
    assert_predicate seller.vehicles.last.photos, :attached?
  end
end
