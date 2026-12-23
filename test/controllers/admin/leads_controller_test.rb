require "test_helper"

class Admin::LeadsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = User.create!(
      email: "admin@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      full_name: "Admin User",
      document_id: "11122233344",
      phone_number: "5554443333",
      address_street: "Admin Ave",
      address_number: "42",
      address_neighborhood: "Center",
      address_city: "Miami",
      address_state: "FL",
      address_zip_code: "33101",
      address_country: "US",
      role: :admin
    )

    @lead = leads(:one)
  end

  test "admin can view leads board" do
    sign_in @admin

    get admin_leads_url

    assert_response :success
    assert_includes response.body, "Leads Management"
    assert_includes response.body, @lead.name
  end

  test "the board shows real totals and readable interests" do
    sign_in @admin
    @lead.update!(interested_in: [ "brand:BYD", "max_price:43000" ])

    get admin_leads_url

    assert_select "##{ActionView::RecordIdentifier.dom_id(@lead)} li", text: "Max price: $43,000"
    assert_select ".kpi", text: /Total Leads\s+#{Lead.count}\s/
    assert_select ".kpi", text: /Revenue Potential/, count: 0
  end

  test "a lead that can't be saved comes back in the open form" do
    sign_in @admin

    post admin_leads_url, params: { lead: { name: "No Email", interested_in: [ "SUV" ] } }

    assert_response :unprocessable_entity
    assert_select "[data-manual-lead-open-value=true] input[value='No Email']"
  end

  test "admin can move a lead to another status" do
    sign_in @admin

    patch update_status_admin_lead_url(@lead), params: { status: "qualified" }

    assert_redirected_to admin_leads_url(anchor: "lead_#{@lead.id}")
    assert_equal "qualified", @lead.reload.status
  end

  test "admin can create a manual referral lead" do
    sign_in @admin

    assert_difference("Lead.count", 1) do
      post admin_leads_url, params: {
        lead: {
          name: "Manual Lead",
          email: "manuallead@example.com",
          phone: "+1 555 101 2020",
          interested_in: [ "brand:BMW", "model:M4", "city:New York" ]
        }
      }
    end

    created_lead = Lead.order(:created_at).last
    assert_redirected_to admin_leads_url(anchor: "lead_#{created_lead.id}")
    assert_equal "referral", created_lead.source
    assert_equal [ "brand:BMW", "model:M4", "city:New York" ], created_lead.interested_in
  end
end
