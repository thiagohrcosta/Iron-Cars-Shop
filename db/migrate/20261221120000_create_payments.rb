class CreatePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :payments do |t|
      t.references :negotiation, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.bigint :amount_cents, null: false
      t.bigint :platform_fee_cents, null: false
      t.bigint :seller_amount_cents, null: false
      t.string :kinko_charge_id
      t.string :kinko_code
      t.string :kinko_checkout_url
      t.boolean :livemode, null: false, default: false
      t.datetime :expires_at
      t.datetime :paid_at
      t.timestamps
    end

    add_index :payments, :kinko_charge_id, unique: true
    # A negotiation has at most one payment in flight or settled; expired and
    # canceled charges can be replaced.
    add_index :payments, :negotiation_id, unique: true, where: "status IN ('pending', 'paid')",
              name: "index_payments_on_negotiation_id_open"
  end
end
