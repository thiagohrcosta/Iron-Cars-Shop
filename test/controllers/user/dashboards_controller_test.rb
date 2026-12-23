require "test_helper"

class User::DashboardsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @seller = create_user("dash-seller@example.com", "Dana Seller")
    @buyer = create_user("dash-buyer@example.com", "Sam Buyer")
    sign_in @seller
  end

  test "shows the seller's own numbers and leads" do
    listing = VehicleListing.create!(vehicle: create_vehicle(@seller), seller: @seller, status: :published, published_at: Time.current)
    negotiation = Negotiation.open!(listing: listing, buyer: @buyer)
    get user_dashboard_path
    assert_select ".leads .stage", "New lead"

    negotiation.submit_offer!(by: @buyer, price_cents: 1_500_000)

    get user_dashboard_path

    assert_response :success
    assert_select "h1", "Your Dealership Overview"
    assert_select ".leads tbody tr", 1
    assert_select ".leads", /Sam Buyer.*Offer to review/m
    assert_select ".funnel-chart dd", "1"
  end

  test "invites a new seller to start" do
    get user_dashboard_path

    assert_response :success
    assert_select ".panel__empty", 2
  end

  test "opens a past month and falls back to this one for a bad or future month" do
    travel_to Time.zone.parse("2026-11-20 12:00") do
      sign_in @seller
      { "2026-09" => "September Goals", "2027-05" => "November Goals", "2026-99" => "November Goals", "99999999-01" => "November Goals" }.each do |month, title|
        get user_dashboard_path(month: month)
        assert_select "#goals-title", title
      end
    end
  end

  test "offers Kinko until the seller has an account, then shows the payouts" do
    get user_dashboard_path
    assert_select ".kinko-panel a[href='#{edit_user_kinko_account_path}']", "Connect Kinko"

    @seller.update!(kinko_account_uuid: SELLER_KINKO_ACCOUNT)
    get user_dashboard_path
    assert_select ".kinko-panel", /Automatic payouts are on.*On the way/m
  end

  test "sends visitors to the login page" do
    sign_out @seller
    get user_dashboard_path
    assert_redirected_to new_user_session_path
  end
end
