require "application_system_test_case"

class AdminLeadsTest < ApplicationSystemTestCase
  include Devise::Test::IntegrationHelpers

  test "an admin searches the board, adds a lead and edits it" do
    sign_in create_user(role: :admin)
    visit admin_leads_path

    find("[aria-label='Search leads']").set("sedan")
    assert_selector ".lead-card", count: 1, text: "Jamie Lee"
    find("[aria-label='Search leads']").set("")

    click_button "Add Lead"
    within "dialog" do
      fill_in "Name", with: "Rose Tyler"
      fill_in "Email", with: "rose@example.com"
      fill_in "Looking for", with: "brand:BMW"
      click_button "Add"
      assert_selector ".lead-tag", text: "brand:BMW"
      click_button "Create Lead"
    end
    assert_selector ".lead-column--new .lead-card", text: "Rose Tyler"
    assert_no_selector "dialog[open]"

    within(".lead-card", text: "Rose Tyler") { click_button "Edit" }
    within "dialog" do
      fill_in "Phone", with: "+1 555 0100"
      click_button "Save Changes"
    end
    assert_selector ".lead-card", text: "+1 555 0100"
  end
end
