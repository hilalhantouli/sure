require "test_helper"

# Which per-account inputs the settings form offers, and source links.
class Zakat::Madhhab::ShafiiSettingsTest < ActiveSupport::TestCase
  setup do
    @madhhab = Zakat::Madhhab::Shafii.new
  end

  test "plain cash accounts have nothing to set" do
    assert_empty fields(Depository, "checking")
    assert_empty fields(Crypto, nil)
    assert_empty fields(CreditCard, nil)
  end

  test "HSA and locked investments ask whether they can be withdrawn" do
    assert_equal %i[withdrawable zakatable_percent], fields(Depository, "hsa")
    assert_equal %i[withdrawable zakatable_percent], fields(Investment, "401k")
  end

  test "shares ask for intent and the company percent" do
    assert_equal %i[intent company_zakatable_percent], fields(Investment, "brokerage")
    assert_equal %i[intent company_zakatable_percent], fields(Investment, nil)
  end

  test "property and vehicles ask for intent, acquisition and intent changes" do
    expected = %i[intent acquisition_method new_intent intent_changed_on]
    assert_equal expected, fields(Property, "single_family_home")
    assert_equal expected, fields(Vehicle, nil)
  end

  test "gold asks for weight and karat, silver for weight and purity" do
    assert_equal %i[weight_grams karat], fields(OtherAsset, "hoarded_jewelry")
    assert_equal %i[weight_grams karat], fields(Investment, "gold")
    assert_equal %i[weight_grams purity], fields(OtherAsset, "silver_savings")
  end

  test "worn jewelry has nothing to set; receivables ask about the debtor" do
    assert_empty fields(OtherAsset, "worn_jewelry")
    assert_equal %i[debtor_status], fields(OtherAsset, "receivable")
    assert_equal %i[zakatable_percent], fields(OtherAsset, nil)
  end

  test "source links: one or several URLs, none for a missing source" do
    assert_equal [ "https://sunnah.com/abudawud:1573" ], @madhhab.source_urls(:abu_dawud_1573)
    assert_equal 2, @madhhab.source_urls(:al_jaziri).size
    assert_empty @madhhab.source_urls(nil)
  end

  private
    def fields(klass, subtype)
      @madhhab.setting_fields(Account.new(accountable: klass.new(subtype: subtype), currency: "USD", balance: 0))
    end
end
