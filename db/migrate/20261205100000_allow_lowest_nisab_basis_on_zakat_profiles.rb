# Hanbali uses the lower of the gold and silver nisabs ("lowest" basis,
# docs/zakat/madhhabs/hanbali.md D-05).
class AllowLowestNisabBasisOnZakatProfiles < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :zakat_profiles, name: "chk_zakat_profiles_nisab_basis"
    add_check_constraint :zakat_profiles, "nisab_basis IN ('gold', 'silver', 'lowest')", name: "chk_zakat_profiles_nisab_basis"
  end

  def down
    execute "UPDATE zakat_profiles SET nisab_basis = 'gold' WHERE nisab_basis = 'lowest'"
    remove_check_constraint :zakat_profiles, name: "chk_zakat_profiles_nisab_basis"
    add_check_constraint :zakat_profiles, "nisab_basis IN ('gold', 'silver')", name: "chk_zakat_profiles_nisab_basis"
  end
end
