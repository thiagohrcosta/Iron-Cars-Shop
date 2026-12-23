class AddAmountRefundedCentsToPayments < ActiveRecord::Migration[8.1]
  def change
    add_column :payments, :amount_refunded_cents, :bigint, null: false, default: 0
  end
end
