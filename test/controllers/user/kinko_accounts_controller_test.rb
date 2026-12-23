require "test_helper"

class User::KinkoAccountsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @seller = create_user
    sign_in @seller
  end

  test "the seller saves the Kinko account they want to be paid on" do
    get edit_user_kinko_account_url
    assert_select "input[name='user[kinko_account_uuid]']"

    patch user_kinko_account_url, params: { user: { kinko_account_uuid: " 0B8F8A3E-5F0C-4A52-9D53-0E3A3B1F7C11 ", current_password: "Password123!" } }

    assert_redirected_to edit_user_kinko_account_url
    follow_redirect!
    assert_select ".kinko-settings-notice", text: /Your Kinko account was saved/
    assert_equal "0b8f8a3e-5f0c-4a52-9d53-0e3a3b1f7c11", @seller.reload.kinko_account_uuid
  end

  test "changing where the money goes takes the current password" do
    patch user_kinko_account_url, params: { user: { kinko_account_uuid: KinkoTestHelper::SELLER_KINKO_ACCOUNT, current_password: "wrong" } }

    assert_response :unprocessable_entity
    assert_nil @seller.reload.kinko_account_uuid
  end

  test "an account number that isn't a Kinko account is refused" do
    patch user_kinko_account_url, params: { user: { kinko_account_uuid: "12345", current_password: "Password123!" } }

    assert_response :unprocessable_entity
    assert_select ".kinko-settings-errors", text: /must be a Kinko account number/
    assert_nil @seller.reload.kinko_account_uuid
  end
end
