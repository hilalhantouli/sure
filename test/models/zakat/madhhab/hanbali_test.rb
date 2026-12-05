require "test_helper"

# Hanbali rules (docs/zakat/madhhabs/hanbali.md). Prices as in hanbali.md §5:
# gold 100 per gram, silver 1.20 per gram.
class Zakat::Madhhab::HanbaliTest < ActiveSupport::TestCase
  setup do
    @hanbali = Zakat::Madhhab::Hanbali.new
    @shafii = Zakat::Madhhab::Shafii.new
  end

  test "is registered as hanbali" do
    assert_instance_of Zakat::Madhhab::Hanbali, Zakat::Madhhab.for("hanbali")
    assert_equal "hanbali", @hanbali.key
  end

  # D-01, D-03, D-04
  test "rate and metal nisabs are the same as Shafi'i" do
    assert_equal BigDecimal("0.025"), @hanbali.rate
    assert_equal 85, @hanbali.nisab_grams(:gold)
    assert_equal 595, @hanbali.nisab_grams(:silver)
  end

  # D-06, D-07
  test "every category, trade included, is checked every day" do
    %i[cash gold silver shares trade].each do |category|
      assert_equal :every_day, @hanbali.nisab_rule(category), category
    end
    assert_equal :end_of_hawl, @shafii.nisab_rule(:trade), "Shafi'i is unchanged"
  end

  # D-08, D-12, D-45, D-05
  test "engine options: debts deducted, combined nisab, pooled lots, lowest basis" do
    assert @hanbali.deduct_debts?
    assert @hanbali.combined_nisab?
    assert @hanbali.pooled_lots?
    assert @hanbali.lots?
    assert_equal "lowest", @hanbali.default_nisab_basis
  end

  test "Shafi'i keeps its engine options" do
    assert_not @shafii.deduct_debts?
    assert_not @shafii.combined_nisab?
    assert_not @shafii.pooled_lots?
    assert_equal "gold", @shafii.default_nisab_basis
  end

  # D-05, T-B1
  test "lowest basis: the cash nisab is the lower of the two" do
    assert_equal 714, @hanbali.money_nisab(basis: "lowest", gold_price_per_gram: 100, silver_price_per_gram: 1.2)
  end

  test "lowest basis with one price uses that price; with none there is no nisab" do
    assert_equal 8500, @hanbali.money_nisab(basis: "lowest", gold_price_per_gram: 100, silver_price_per_gram: nil)
    assert_equal 714, @hanbali.money_nisab(basis: "lowest", gold_price_per_gram: nil, silver_price_per_gram: 1.2)
    assert_nil @hanbali.money_nisab(basis: "lowest", gold_price_per_gram: nil, silver_price_per_gram: nil)
  end

  test "gold and silver bases still work as chosen" do
    assert_equal 8500, @hanbali.money_nisab(basis: "gold", gold_price_per_gram: 100, silver_price_per_gram: 1.2)
    assert_equal 714, @hanbali.money_nisab(basis: "silver", gold_price_per_gram: 100, silver_price_per_gram: 1.2)
  end

  # D-13, T-B5, T-B6
  test "nisab parts: gold and silver by parts, money by value" do
    parts = @hanbali.nisab_parts(gold_grams: 50, silver_grams: 300, money: 0, money_nisab: 714)
    assert_in_delta 1.092, parts, 0.001
    assert @hanbali.meets_nisab?(parts, 1)

    parts = @hanbali.nisab_parts(gold_grams: 40, silver_grams: 0, money: 400, money_nisab: 714)
    assert_in_delta 1.031, parts, 0.001
  end

  test "nisab parts below one do not meet the nisab" do
    parts = @hanbali.nisab_parts(gold_grams: 0, silver_grams: 0, money: 713.99, money_nisab: 714)
    assert_not @hanbali.meets_nisab?(parts, 1)
    assert @hanbali.meets_nisab?(@hanbali.nisab_parts(gold_grams: 0, silver_grams: 0, money: 714, money_nisab: 714), 1)
  end

  test "nisab parts need a cash nisab" do
    assert_nil @hanbali.nisab_parts(gold_grams: 100, silver_grams: 0, money: 0, money_nisab: nil)
  end

  # D-08, D-09, D-43
  test "every liability is deducted, with the Zad source" do
    [ CreditCard, Loan, OtherLiability ].each do |klass|
      ruling = rule(klass, nil)
      assert_nil ruling.category
      assert_equal :liability_deducted, ruling.rule_key
      assert_equal :zad_mushayqih, ruling.source_key
    end
    assert_equal :liability_not_deducted, @shafii.ruling_for(account(CreditCard, nil), nil).rule_key
  end

  # hanbali.md §2: "same mapping as Shafi'i"
  test "account mapping matches Shafi'i for every asset case" do
    cases = [
      [ Depository, "checking", nil ], [ Depository, "cd", nil ], [ Depository, "hsa", nil ],
      [ Depository, "hsa", { withdrawable: true, zakatable_percent: 80 } ],
      [ Investment, "brokerage", nil ], [ Investment, "brokerage", { intent: "trade" } ],
      [ Investment, "brokerage", { company_zakatable_percent: 30 } ], [ Investment, "fd", nil ],
      [ Investment, "gold_etf", nil ], [ Investment, "401k", nil ],
      [ Investment, "roth_ira", { withdrawable: true, zakatable_percent: 60 } ],
      [ Crypto, nil, nil ], [ Property, "single_family_home", nil ], [ Property, "agri_land", nil ],
      [ Property, nil, { intent: "trade", acquisition_method: "purchase" } ], [ Vehicle, nil, nil ],
      [ OtherAsset, "gold_savings", nil ], [ OtherAsset, "silver_savings", nil ],
      [ OtherAsset, "hoarded_jewelry", nil ], [ OtherAsset, "worn_jewelry", nil ],
      [ OtherAsset, "collectibles", nil ], [ OtherAsset, "receivable", nil ],
      [ OtherAsset, "receivable", { debtor_status: "insolvent" } ], [ OtherAsset, "inventory", nil ],
      [ OtherAsset, nil, nil ], [ OtherAsset, nil, { zakatable_percent: 40 } ]
    ]

    cases.each do |klass, subtype, attrs|
      acc = account(klass, subtype)
      set = attrs && ZakatAccountSetting.new(**attrs)
      hanbali = @hanbali.ruling_for(acc, set)
      shafii = @shafii.ruling_for(acc, set)
      assert_equal [ shafii.category, shafii.percent, shafii.rule_key ], [ hanbali.category, hanbali.percent, hanbali.rule_key ],
                   "#{klass} #{subtype} #{attrs}"
    end
  end

  # D-14, D-15, T-B10
  test "worn jewelry is exempt and hoarded jewelry counts as gold" do
    worn = rule(OtherAsset, "worn_jewelry", weight_grams: 100, karat: 21)
    assert_not worn.zakatable?
    assert_equal :kashshaf_2_234, worn.source_key

    hoard = rule(OtherAsset, "hoarded_jewelry")
    assert_equal :gold, hoard.category
    assert_equal :umdat_mushayqih, hoard.source_key
  end

  # D-16
  test "mixed gold counts by its pure content" do
    acc = account(OtherAsset, "hoarded_jewelry")
    assert_equal 87.5, @hanbali.pure_grams(acc, ZakatAccountSetting.new(weight_grams: 100, karat: 21))
  end

  # D-31, D-32 (Q3), D-34, T-B11
  test "trade intent: bought counts; inherited does not; personal to trade stays exempt" do
    bought = rule(Property, nil, intent: "trade", acquisition_method: "purchase")
    assert_equal :trade, bought.category
    assert_equal :trade_goods, bought.rule_key
    assert_equal :mughni_2_336, bought.source_key

    inherited = rule(Property, nil, intent: "trade", acquisition_method: "inheritance")
    assert_not inherited.zakatable?
    assert_equal :trade_intent_inherited, inherited.rule_key
    assert_equal :mughni_2_336, inherited.source_key

    changed = rule(Vehicle, nil, new_intent: "trade", intent_changed_on: 10.days.ago.to_date)
    assert_not changed.zakatable?
    assert_includes changed.notes, :trade_needs_sale_and_purchase
  end

  # D-32, Q3: accepting a gift is the owner's own act
  test "a gift accepted with trade intent is trade goods" do
    gift = rule(Vehicle, nil, intent: "trade", acquisition_method: "gift")
    assert_equal :trade, gift.category
    assert_equal 100, gift.percent
    assert_equal :trade_goods_gift, gift.rule_key
    assert_equal :zad_shinqiti_urud, gift.source_key

    shafii = @shafii.ruling_for(account(Vehicle, nil), ZakatAccountSetting.new(intent: "trade", acquisition_method: "gift"))
    assert_not shafii.zakatable?, "Shafi'i still excludes gifts"
  end

  test "a gift without trade intent stays exempt" do
    assert_not rule(Vehicle, nil, acquisition_method: "gift").zakatable?
  end

  test "a gifted trade good changed to personal use stops on the change date" do
    setting = ZakatAccountSetting.new(intent: "trade", acquisition_method: "gift", new_intent: "personal", intent_changed_on: Date.new(2026, 6, 1))
    acc = account(Vehicle, nil)

    assert_equal 100, @hanbali.percent_for(acc, setting, Date.new(2026, 5, 31))
    assert_equal 0, @hanbali.percent_for(acc, setting, Date.new(2026, 6, 1))
  end

  # D-33
  test "trade to personal stops from the change date" do
    setting = ZakatAccountSetting.new(intent: "trade", acquisition_method: "purchase", new_intent: "personal", intent_changed_on: Date.new(2026, 6, 1))
    acc = account(Property, nil)

    assert_equal 100, @hanbali.percent_for(acc, setting, Date.new(2026, 5, 31))
    assert_equal 0, @hanbali.percent_for(acc, setting, Date.new(2026, 6, 1))
  end

  # D-38, D-39
  test "receivables: solvent counts with the pay-on-collection note; insolvent is paid for past years when collected" do
    solvent = rule(OtherAsset, "receivable")
    assert_equal :cash, solvent.category
    assert_includes solvent.notes, :may_pay_on_collection
    assert_equal :al_jaziri_hanbali_receivables, solvent.source_key

    insolvent = rule(OtherAsset, "receivable", debtor_status: "insolvent")
    assert_not insolvent.zakatable?
    assert_includes insolvent.notes, :pay_past_years_when_collected
    assert_not_includes @shafii.ruling_for(account(OtherAsset, "receivable"), nil).notes, :may_pay_on_collection
  end

  # D-41
  test "inventory is trade goods" do
    ruling = rule(OtherAsset, "inventory")
    assert_equal :trade, ruling.category
    assert_equal :zad_shinqiti_urud, ruling.source_key
  end

  test "modern assets with no classical text have no source" do
    assert_nil rule(Crypto, nil).source_key
    assert_nil rule(Investment, "401k").source_key
    assert_nil rule(Investment, "brokerage").source_key
  end

  test "every rule source points to a Hanbali source with a link" do
    Zakat::Madhhab::Hanbali::RULE_SOURCES.each_value do |key|
      assert_not_empty @hanbali.source_urls(key), key
    end
    assert_equal 2, @hanbali.source_urls(:hawashi_quaymi).size
    assert_empty @hanbali.source_urls(:abu_dawud_1573), "Shafi'i sources are not reused"
    assert_equal [ "https://sunnah.com/abudawud:1573" ], @shafii.source_urls(:abu_dawud_1573)
  end

  test "every Hanbali rule, note and source has an English label" do
    I18n.with_locale(:en) do
      Zakat::Madhhab::Hanbali::SOURCES.each_key { |key| assert I18n.exists?("zakats.sources.#{key}"), key }
      assert I18n.exists?("zakats.rules.liability_deducted")
      assert I18n.exists?("zakats.notes.may_pay_on_collection")
      assert I18n.exists?("zakats.rules.trade_goods_gift")
      assert I18n.exists?("zakats.rules.trade_intent_inherited")
    end
  end

  private
    def account(klass, subtype)
      Account.new(accountable: klass.new(subtype: subtype), currency: "USD", balance: 0)
    end

    def rule(klass, subtype, **attrs)
      @hanbali.ruling_for(account(klass, subtype), attrs.any? ? ZakatAccountSetting.new(**attrs) : nil)
    end
end
