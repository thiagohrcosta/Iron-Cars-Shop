require "application_system_test_case"

class ModelFilterTest < ApplicationSystemTestCase
  setup do
    seller = create_user
    @byd, @audi = [ [ "BYD", "Seal" ], [ "Audi", "A4" ] ].map do |brand_name, model_name|
      brand = Brand.create!(user: seller, name: brand_name, slug: brand_name.downcase, description: brand_name, country: "US", founded_in: "1916")
      CarModel.create!(user: seller, brand: brand, name: model_name, slug: model_name.downcase, description: model_name, body_type: :sedan)
    end
  end

  test "the home search offers only the models of the chosen brand" do
    visit root_path
    assert_equal [ "A4", "Seal" ], offered_models

    select "A4", from: "car_model_id"
    select "BYD", from: "brand_id"
    assert_equal [ "Seal" ], offered_models
    assert_equal "", find_field("car_model_id").value

    select "Brand", from: "brand_id"
    assert_equal [ "A4", "Seal" ], offered_models
  end

  test "changing the brand on the listings drops the previous brand's model" do
    visit cars_path(brand_id: @audi.brand_id, car_model_id: @audi.id)
    assert_equal [ "A4" ], offered_models

    select "BYD", from: "brand_id"
    assert_current_path(/brand_id=#{@byd.brand_id}&car_model_id=(&|\z)/)
    assert_equal [ "Seal" ], offered_models
  end

  private

  def offered_models
    find_field("car_model_id")
    evaluate_script("[...document.querySelectorAll('[name=car_model_id] optgroup:not([hidden]) option')].map(o => o.label)").sort
  end
end
