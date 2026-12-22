class AddKinkoAccountUuidToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :kinko_account_uuid, :string
  end
end
