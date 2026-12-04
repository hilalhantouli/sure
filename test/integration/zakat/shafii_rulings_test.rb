require "test_helper"

# Reads real fixture accounts and saved zakat settings from the database and
# checks the Shafi'i ruling for each, as the calculator will.
class Zakat::ShafiiRulingsTest < ActiveSupport::TestCase
  setup do
    @user = users(:family_admin)
    @profile = zakat_profiles(:family_admin)
    @rules = Zakat::Madhhab.for(@profile.madhhab)
  end

  test "maps every fixture account in the user's finances" do
    rulings = rulings_by_account_name

    assert_equal :cash, rulings["Checking Account"].category
    assert_equal :shares, rulings["Robinhood Brokerage Account"].category
    assert_equal :cash, rulings[accounts(:crypto).name].category
    assert_nil rulings[accounts(:property).name].category
    assert_nil rulings[accounts(:vehicle).name].category

    [ accounts(:credit_card), accounts(:loan), accounts(:other_liability) ].each do |debt|
      assert_equal :liability_not_deducted, rulings[debt.name].rule_key
    end
  end

  test "saved settings change the ruling" do
    jewelry = accounts(:other_asset)
    jewelry.accountable.update!(subtype: "hoarded_jewelry")
    setting = @profile.account_settings.find_by!(account: jewelry)

    ruling = @rules.ruling_for(jewelry.reload, setting)
    assert_equal :gold, ruling.category
    assert_equal BigDecimal("87.5"), @rules.pure_grams(jewelry, setting)

    jewelry.accountable.update!(subtype: "worn_jewelry")
    assert_nil @rules.ruling_for(jewelry.reload, setting).category
  end

  test "a saved withdrawable flag makes a retirement account count" do
    ira = @user.family.accounts.create!(
      owner: @user, name: "Old IRA", balance: 20_000, currency: "USD",
      accountable: Investment.new(subtype: "ira")
    )
    assert_nil @rules.category_for(ira, nil)

    setting = @profile.account_settings.create!(account: ira, withdrawable: true, zakatable_percent: 65)

    assert_equal :cash, @rules.category_for(ira, setting.reload)
    assert_equal 65, @rules.percent_for(ira, setting, Date.current)
  end

  private
    def rulings_by_account_name
      settings = @profile.account_settings.index_by(&:account_id)

      @user.finance_accounts.includes(:accountable).to_h do |account|
        [ account.name, @rules.ruling_for(account, settings[account.id]) ]
      end
    end
end
