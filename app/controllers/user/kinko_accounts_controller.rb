# Where a seller is paid: their Kinko account number. Changing it redirects
# money, so it takes the current password, like Devise does for the email.
class User::KinkoAccountsController < ApplicationController
  before_action :authenticate_user!

  def edit
  end

  def update
    if current_user.update_with_password(kinko_account_params)
      redirect_to edit_user_kinko_account_path, notice: "Your Kinko account was saved. Kinko sales are paid out to it."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def kinko_account_params
    params.expect(user: [ :kinko_account_uuid, :current_password ])
  end
end
