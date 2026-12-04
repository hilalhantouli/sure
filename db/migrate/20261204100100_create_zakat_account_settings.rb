class CreateZakatAccountSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :zakat_account_settings, id: :uuid do |t|
      t.references :zakat_profile, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      # Cascade so deleting an account also drops its zakat settings.
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :intent
      t.string :acquisition_method
      t.string :new_intent
      t.string :debtor_status
      t.date :intent_changed_on
      t.boolean :withdrawable
      t.decimal :zakatable_percent, precision: 5, scale: 2
      t.decimal :company_zakatable_percent, precision: 5, scale: 2
      t.decimal :weight_grams, precision: 12, scale: 3
      t.integer :karat
      t.integer :purity
      t.timestamps
    end

    add_index :zakat_account_settings, [ :zakat_profile_id, :account_id ], unique: true

    add_check_constraint :zakat_account_settings,
      "zakatable_percent IS NULL OR (zakatable_percent >= 0 AND zakatable_percent <= 100)",
      name: "chk_zakat_account_settings_zakatable_percent"
    add_check_constraint :zakat_account_settings,
      "company_zakatable_percent IS NULL OR (company_zakatable_percent >= 0 AND company_zakatable_percent <= 100)",
      name: "chk_zakat_account_settings_company_zakatable_percent"
    add_check_constraint :zakat_account_settings,
      "weight_grams IS NULL OR weight_grams >= 0",
      name: "chk_zakat_account_settings_weight_grams"
  end
end
