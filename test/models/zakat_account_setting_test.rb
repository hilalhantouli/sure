require "test_helper"

class ZakatAccountSettingTest < ActiveSupport::TestCase
  setup do
    @profile = zakat_profiles(:family_admin)
    @account = accounts(:depository)
  end

  test "valid with only a profile and an account" do
    assert ZakatAccountSetting.new(zakat_profile: @profile, account: @account).valid?
  end

  test "an account has one setting per profile" do
    duplicate = ZakatAccountSetting.new(zakat_profile: @profile, account: accounts(:other_asset))

    assert_not duplicate.valid?
    assert_includes duplicate.errors.attribute_names, :account_id
  end

  test "percents must be between 0 and 100" do
    setting = ZakatAccountSetting.new(zakat_profile: @profile, account: @account,
                                      zakatable_percent: 101, company_zakatable_percent: -1)

    assert_not setting.valid?
    assert_includes setting.errors.attribute_names, :zakatable_percent
    assert_includes setting.errors.attribute_names, :company_zakatable_percent
  end

  test "the database rejects a percent above 100" do
    setting = ZakatAccountSetting.new(zakat_profile: @profile, account: @account, zakatable_percent: 150)

    assert_raises(ActiveRecord::StatementInvalid) { setting.save!(validate: false) }
  end

  test "accepts the supported karats, including 14k" do
    [ 24, 22, 21, 18, 14 ].each do |karat|
      assert ZakatAccountSetting.new(zakat_profile: @profile, account: @account, karat: karat).valid?, "#{karat}k should be valid"
    end

    setting = ZakatAccountSetting.new(zakat_profile: @profile, account: @account, karat: 10)
    assert_not setting.valid?
    assert_includes setting.errors.attribute_names, :karat
  end

  test "rejects bad purity, weight and option values" do
    setting = ZakatAccountSetting.new(
      zakat_profile: @profile, account: @account,
      purity: 1001, weight_grams: 0,
      intent: "speculation", new_intent: "long_term",
      acquisition_method: "theft", debtor_status: "unknown"
    )

    assert_not setting.valid?
    %i[purity weight_grams intent new_intent acquisition_method debtor_status].each do |attribute|
      assert_includes setting.errors.attribute_names, attribute
    end
  end

  test "an intent change date needs the new intent" do
    setting = ZakatAccountSetting.new(zakat_profile: @profile, account: @account, intent_changed_on: Date.current)

    assert_not setting.valid?
    assert_includes setting.errors.attribute_names, :new_intent
  end

  test "rejects another member's unshared account" do
    member_account = @account.family.accounts.create!(
      owner: users(:family_member), name: "Member savings", balance: 1000,
      currency: "USD", accountable: Depository.new
    )
    setting = ZakatAccountSetting.new(zakat_profile: @profile, account: member_account)

    assert_not setting.valid?
    assert_includes setting.errors.attribute_names, :account
  end

  test "accepts an account shared into the user's finances" do
    member_profile = ZakatProfile.create!(user: users(:family_member))

    # The fixture shares the admin's checking account with the member, included in finances.
    assert ZakatAccountSetting.new(zakat_profile: member_profile, account: accounts(:depository)).valid?
  end

  test "rejects an account from another family" do
    other_family = families(:empty)
    foreign_account = other_family.accounts.create!(
      name: "Foreign", balance: 1, currency: "USD", accountable: Depository.new
    )
    setting = ZakatAccountSetting.new(zakat_profile: @profile, account: foreign_account)

    assert_not setting.valid?
    assert_includes setting.errors.attribute_names, :account
  end

  test "deleting the account deletes its setting in the database" do
    account = @account.family.accounts.create!(
      owner: users(:family_admin), name: "Gold bar", balance: 0,
      currency: "USD", accountable: OtherAsset.new(subtype: "gold_savings")
    )
    setting = ZakatAccountSetting.create!(zakat_profile: @profile, account: account, weight_grams: 50, karat: 24)

    # Skip callbacks so only the foreign-key cascade can remove the setting.
    Account.where(id: account.id).delete_all

    assert_not ZakatAccountSetting.exists?(setting.id)
  end
end
