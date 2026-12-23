require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home shows the hero, the category links and the featured vehicles" do
    vehicle = create_vehicle(create_user)

    get root_path

    assert_response :success
    assert_select "h1", /Find your\s+next car/
    assert_select "a.category-card", 5
    assert_select "a[href=?]", cars_path(body_type: "truck"), text: /Pickup/
    assert_select ".vehicle-card h3", vehicle.full_name
    assert_select ".vehicle-card__meta p", "$58,000"
  end

  test "home renders without any vehicle" do
    get root_path

    assert_response :success
    assert_select ".vehicle-card", 0
    assert_select ".featured-grid p", "New listings are on their way."
  end

  test "home search lists the models under their brand and submits to the listings" do
    model = create_car_model(create_user)

    get root_path

    assert_select "form.search-strip[action=?][method=get]", cars_path do
      assert_select "select[name=brand_id] option[value=?]", model.brand_id.to_s, model.brand.name
      assert_select "select[name=car_model_id] optgroup[label=?] option[value=?]", model.brand.name, model.id.to_s
      assert_select "select[name=min_year]"
      assert_select "select[name=max_price]"
      assert_select "input[name=location]"
    end
  end

  test "home does not query more as brands and vehicles grow" do
    seller = create_user
    get root_path

    create_vehicle(seller)
    with_one = count_queries { get root_path }

    2.times { create_vehicle(seller) }
    with_three = count_queries { get root_path }

    assert_operator with_one, :>, 0
    assert_equal with_one, with_three
  end

  test "crm presents the funnel, every pipeline stage and the plans we sell" do
    get crm_path

    assert_response :success
    assert_select "h1", /Every lead answered/
    assert_select ".funnel__steps li", 5
    assert_select ".board__column", Lead::PIPELINE_STAGES.size
    Subscription::PLANS.each do |plan|
      assert_select ".plan h3", plan[:title]
      assert_select ".plan__price", plan[:price]
    end
    assert_select ".plan a[href=?]", user_analytics_path, count: Subscription::PLANS.size
  end

  test "the menu and the footer lead to the crm" do
    get root_path
    assert_select ".site-nav__links a[href=?]", crm_path, text: "CRM"
    assert_select ".site-footer a[href=?]", crm_path

    get crm_path
    assert_select ".site-nav__links a[aria-current=page]", text: "CRM", count: 1
  end

  private

  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:cached] || payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  test "crm page shows how a sale is split with Kinko" do
    get crm_path

    assert_select "#kinko .kinko-flow strong", 3
    assert_select "#kinko .kinko-flow", /\$35,500\.00.*\$3,550\.00.*\$31,950\.00/m
  end

  test "home and crm pages show the customer journey up to the Kinko payout" do
    [ root_path, crm_path ].each do |path|
      get path
      assert_select ".journey li", 6
      assert_select ".journey li:last-child", /Kinko pays/
    end
  end
end
