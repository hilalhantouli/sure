require "application_system_test_case"

class ZakatsTest < ApplicationSystemTestCase
  setup do
    @user = users(:family_admin)
    account = @user.family.accounts.create!(owner: @user, name: "Zakat savings", balance: 0, currency: "USD",
                                            accountable: Depository.new(subtype: "savings"))
    # 10,000 for more than one Hijri year, above the 8,500 nisab (gold at 100 per gram).
    Balance.create!(account: account, date: 400.days.ago.to_date, currency: "USD", balance: 10_000, start_cash_balance: 10_000)
    sign_in @user
  end

  test "the zakat page shows 2.5 percent of the balance as due" do
    visit zakat_path

    assert_selector "h1", text: "Zakat"
    assert_selector "#zakat_due", text: "$250.00"
    assert_selector "#zakat_remaining", text: "$250.00"
    assert_selector "#zakat_explanation", text: "Zakat savings"
  end
end
