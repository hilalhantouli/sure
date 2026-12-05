require "test_helper"

class ZakatsControllerTest < ActionDispatch::IntegrationTest
  include EntriesTestHelper

  setup do
    sign_in @user = users(:family_admin)
    @profile = zakat_profiles(:family_admin) # gold 100 per gram: nisab 8,500 USD
    @account = @user.family.accounts.create!(owner: @user, name: "Zakat savings", balance: 0, currency: "USD",
                                             accountable: Depository.new(subtype: "savings"))
    Balance.create!(account: @account, date: 400.days.ago.to_date, currency: "USD", balance: 10_000, start_cash_balance: 10_000)
  end

  test "shows due, paid and remaining from the user's balances" do
    get zakat_path

    assert_response :success
    assert_select "#zakat_due", text: "$250.00"
    assert_select "#zakat_paid", text: "$0.00"
    assert_select "#zakat_remaining", text: "$250.00"
  end

  test "the first visit creates the Zakat category once" do
    @user.family.categories.zakat.destroy_all

    assert_difference -> { @user.family.categories.zakat.count }, 1 do
      get zakat_path
      get zakat_path
    end
  end

  test "a Zakat category payment lowers the remaining amount" do
    zakat = Category.find_or_create_zakat!(@user.family)
    create_transaction(account: @account, amount: 100, category: zakat, date: 2.days.ago.to_date)

    get zakat_path

    assert_select "#zakat_paid", text: "$100.00"
    assert_select "#zakat_remaining", text: "$150.00"
  end

  test "explains each account with its rule and source, and lists debts as not deducted" do
    get zakat_path

    assert_select "#zakat_explanation", text: /Zakat savings/
    assert_select "#zakat_explanation", text: /Cash and deposits count in full/
    assert_select "#zakat_explanation a[href='#{Zakat::Madhhab::Shafii::SOURCES[:seekersguidance_savings]}']"
    assert_select "#zakat_liabilities", text: /Not deducted \(Shafi'i\)/
  end

  test "shows the monthly breakdown and the rules section" do
    get zakat_path

    assert_select "#zakat_monthly tbody tr", count: 12
    assert_select "#zakat_rules"
  end

  test "asks for a price when none is entered" do
    @profile.update!(gold_price_per_gram: nil)

    get zakat_path

    assert_response :success
    assert_select "#zakat_alerts", text: /Enter today's gold price per gram/
  end

  test "works for a user without a profile" do
    sign_in users(:family_member)

    get zakat_path

    assert_response :success
    assert_select "h1", text: "Zakat"
  end

  test "update saves prices and the nisab basis" do
    patch zakat_path, params: { zakat_profile: { gold_price_per_gram: "120.5", nisab_basis: "silver", silver_price_per_gram: "1.5" } }

    assert_redirected_to zakat_path
    @profile.reload
    assert_equal 120.5, @profile.gold_price_per_gram
    assert_equal "silver", @profile.nisab_basis
  end

  test "update creates a profile for a user without one" do
    member = users(:family_member)
    sign_in member

    assert_difference -> { ZakatProfile.count }, 1 do
      patch zakat_path, params: { zakat_profile: { gold_price_per_gram: "100" } }
    end
    assert_equal 100, member.reload.zakat_profile.gold_price_per_gram
  end

  test "update rejects a negative price" do
    patch zakat_path, params: { zakat_profile: { gold_price_per_gram: "-1" } }

    assert_redirected_to zakat_path
    assert flash[:alert].present?
    assert_equal 100, @profile.reload.gold_price_per_gram
  end

  test "shows the sync banner while balances update" do
    Sync.create!(syncable: @account)

    get zakat_path

    assert_select "#zakat_alerts", text: /Balances are updating; figures may change/
  end

  test "no sync banner when nothing is syncing" do
    get zakat_path

    assert_select "#zakat_alerts", text: /Balances are updating/, count: 0
  end

  test "a user with no accounts sees the empty state and the settings" do
    sign_in users(:empty)

    get zakat_path

    assert_response :success
    assert_select "h2, p", text: "No accounts yet"
    assert_select "#zakat_settings form"
    assert_select "#zakat_explanation", count: 0
  end

  test "the summary asks for a price when none is entered" do
    @profile.update!(gold_price_per_gram: nil)

    get zakat_path

    assert_select "section", text: /Enter today's gold or silver price below to compute the cash nisab/
  end

  test "picking Hanbali in the settings saves it with the lowest basis" do
    patch zakat_path, params: { zakat_profile: { madhhab: "hanbali", nisab_basis: "gold" } }

    assert_redirected_to zakat_path
    assert_equal "hanbali", @profile.reload.madhhab
    assert_equal "lowest", @profile.nisab_basis
  end

  test "the Hanbali page shows the combined card, deducted debts and the Hanbali rules" do
    @profile.update!(madhhab: "hanbali")

    get zakat_path

    assert_response :success
    assert_select "#zakat_category_combined", text: /All money combined \(Hanbali\)/
    assert_select "#zakat_liabilities", text: /Deducted \(Hanbali\)/
    assert_select "#zakat_rules", text: /Rules \(Hanbali\)/
    assert_select "select[name='zakat_profile[nisab_basis]'] option[value='lowest']"
  end

  test "the Shafi'i settings do not offer the lowest basis" do
    get zakat_path

    assert_select "select[name='zakat_profile[madhhab]'] option[value='hanbali']"
    assert_select "select[name='zakat_profile[nisab_basis]'] option[value='lowest']", count: 0
  end

  test "the sidebar shows the Zakat link without the preview flag" do
    get root_path

    assert_select "a[href='#{zakat_path}']"
  end
end
