require "test_helper"

class Zakat::AccountSettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    @profile = zakat_profiles(:family_admin)
  end

  test "saves a setting for the user's own account" do
    account = accounts(:investment)

    assert_difference -> { @profile.account_settings.count }, 1 do
      patch zakat_account_setting_path(account), params: { zakat_account_setting: { intent: "trade", company_zakatable_percent: "" } }
    end

    assert_redirected_to zakat_path(anchor: "account_settings")
    setting = @profile.account_settings.find_by(account: account)
    assert_equal "trade", setting.intent
    assert_nil setting.company_zakatable_percent
  end

  test "saving again updates the same setting" do
    account = accounts(:other_asset)

    assert_no_difference -> { @profile.account_settings.count } do
      patch zakat_account_setting_path(account), params: { zakat_account_setting: { weight_grams: "50", karat: "18" } }
    end

    setting = zakat_account_settings(:other_asset_gold).reload
    assert_equal 50, setting.weight_grams
    assert_equal 18, setting.karat
  end

  test "rejects another member's unshared account" do
    private_account = @user.family.accounts.create!(owner: users(:family_member), name: "Private", balance: 0, currency: "USD",
                                                    accountable: Depository.new(subtype: "savings"))

    assert_no_difference -> { ZakatAccountSetting.count } do
      patch zakat_account_setting_path(private_account), params: { zakat_account_setting: { withdrawable: "true" } }
    end
    assert_response :not_found
  end

  test "an invalid value is not saved" do
    patch zakat_account_setting_path(accounts(:investment)), params: { zakat_account_setting: { company_zakatable_percent: "150" } }

    assert_redirected_to zakat_path(anchor: "account_settings")
    assert flash[:alert].present?
    assert_nil @profile.account_settings.find_by(account: accounts(:investment))
  end

  test "marking jewelry as worn makes it exempt on the page" do
    account = accounts(:other_asset)
    account.accountable.update!(subtype: "hoarded_jewelry")
    get zakat_path
    assert_select "#zakat_explanation", text: /Hoarded jewelry counts as gold/

    account.accountable.update!(subtype: "worn_jewelry")
    get zakat_path
    assert_select "#zakat_explanation", text: /Worn, permissible jewelry is exempt/
  end
end
