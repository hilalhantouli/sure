require "test_helper"

class ZakatProfileTest < ActiveSupport::TestCase
  setup do
    @user = users(:family_member)
  end

  test "defaults to the Shafi'i madhhab and the gold nisab" do
    profile = ZakatProfile.create!(user: @user)

    assert_equal "shafii", profile.madhhab
    assert_equal "gold", profile.nisab_basis
  end

  test "a user has at most one profile" do
    duplicate = ZakatProfile.new(user: users(:family_admin))

    assert_not duplicate.valid?
    assert_includes duplicate.errors.attribute_names, :user_id
  end

  test "the database also enforces one profile per user" do
    assert_raises ActiveRecord::RecordNotUnique do
      ZakatProfile.new(user: users(:family_admin)).save!(validate: false)
    end
  end

  test "rejects an unknown nisab basis and madhhab" do
    profile = ZakatProfile.new(user: @user, nisab_basis: "copper", madhhab: "other")

    assert_not profile.valid?
    assert_includes profile.errors.attribute_names, :nisab_basis
    assert_includes profile.errors.attribute_names, :madhhab
  end

  test "rejects negative metal prices" do
    profile = ZakatProfile.new(user: @user, gold_price_per_gram: -1, silver_price_per_gram: -1)

    assert_not profile.valid?
    assert_includes profile.errors.attribute_names, :gold_price_per_gram
    assert_includes profile.errors.attribute_names, :silver_price_per_gram
  end

  test "price currency falls back to the family currency" do
    profile = ZakatProfile.new(user: @user)
    assert_equal @user.family.currency, profile.effective_price_currency

    profile.price_currency = "EUR"
    assert_equal "EUR", profile.effective_price_currency
  end

  test "user has one zakat profile" do
    assert_equal zakat_profiles(:family_admin), users(:family_admin).zakat_profile
  end

  test "destroying the profile removes its account settings" do
    profile = zakat_profiles(:family_admin)

    assert_difference -> { ZakatAccountSetting.count }, -profile.account_settings.count do
      profile.destroy!
    end
  end
end
