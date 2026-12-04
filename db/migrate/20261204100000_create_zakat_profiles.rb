class CreateZakatProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :zakat_profiles, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: { unique: true }
      t.string :madhhab, null: false, default: "shafii"
      t.string :nisab_basis, null: false, default: "gold"
      t.decimal :gold_price_per_gram, precision: 19, scale: 4
      t.decimal :silver_price_per_gram, precision: 19, scale: 4
      t.string :price_currency
      t.date :hawl_start_date
      t.timestamps
    end

    add_check_constraint :zakat_profiles, "nisab_basis IN ('gold', 'silver')", name: "chk_zakat_profiles_nisab_basis"
    add_check_constraint :zakat_profiles, "gold_price_per_gram IS NULL OR gold_price_per_gram >= 0", name: "chk_zakat_profiles_gold_price"
    add_check_constraint :zakat_profiles, "silver_price_per_gram IS NULL OR silver_price_per_gram >= 0", name: "chk_zakat_profiles_silver_price"
  end
end
