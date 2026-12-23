class CreatePayouts < ActiveRecord::Migration[8.1]
  def change
    create_table :payouts do |t|
      t.references :payment, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false, default: "pending"
      t.bigint :amount_cents, null: false
      t.string :destination_account_uuid
      t.string :kinko_payout_id
      t.string :failure_code
      t.datetime :paid_at
      t.timestamps
    end

    add_index :payouts, :kinko_payout_id, unique: true
    add_index :payouts, :status
  end
end
