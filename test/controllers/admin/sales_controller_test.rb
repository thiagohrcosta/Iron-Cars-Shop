require "test_helper"

class Admin::SalesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @negotiation = create_accepted_negotiation
    @payment = @negotiation.payments.create!(amount_cents: 3_200_000, status: :paid, paid_at: Time.current, livemode: true)
    @payment.create_payout!(amount_cents: @payment.seller_amount_cents, status: :paid, paid_at: Time.current)
  end

  test "admins see who sold, who bought, the commission and what the seller received" do
    sign_in create_user(role: :admin)

    [ admin_sales_url, admin_dashboard_url ].each do |url|
      get url
      assert_response :success
      assert_select "##{dom_id(@payment)}" do |row|
        [ "Kinko Seller", "Kinko Buyer", "$32,000.00", "$3,200.00", "$28,800.00", "Received" ].each { |text| assert_includes row.text, text }
      end
      assert_select "##{dom_id(@negotiation.seller, :sales)}", text: /\$28,800\.00/
    end
  end

  test "a page number outside the list shows the nearest page" do
    sign_in create_user(role: :admin)

    get admin_sales_url(page: 99)
    assert_select "##{dom_id(@payment)}"
  end

  test "sellers can't see the marketplace's sales" do
    sign_in @negotiation.seller

    get admin_sales_url
    assert_redirected_to user_dashboard_url
  end

  private

  def dom_id(...) = ActionView::RecordIdentifier.dom_id(...)
end
