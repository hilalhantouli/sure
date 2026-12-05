# Hanbali zakat rules (docs/zakat/madhhabs/hanbali.md). The account mapping is
# the same as Shafi'i (hanbali.md §2), so this class reuses it and changes only
# what differs: sources, the daily nisab check for trade goods, debts, the
# combined nisab, pooled lots and the "lowest" cash nisab basis (§0, §4).
#
# Only the madhhab's relied-upon view (mu'tamad) is used. Team decisions
# (hanbali.md §6): every liability is deducted in full (Q1), on the due date
# only (Q2); goods acquired by the owner's own act (purchase or accepted gift)
# with trade intent are trade goods, and only inheritance is excluded (Q3).
class Zakat::Madhhab::Hanbali < Zakat::Madhhab::Shafii
  SOURCES = {
    zad_mushayqih: "https://audio.islamweb.net/audio/lectures/fulltext/347087",
    umdat_mushayqih: "https://audio.islamweb.net/audio/Fulltxt.php?audioid=346513",
    hawashi_quaymi: [ "https://shamela.ws/book/139/199", "https://shamela.ws/book/139/200" ],
    zawaid_zad: "https://shamela.ws/book/808/213",
    al_jaziri_hanbali_hawl: "https://shamela.ws/book/9849/537",
    al_jaziri_hanbali_debts: "https://shamela.ws/book/9849/538",
    al_jaziri_hanbali_receivables: "https://shamela.ws/book/9849/546",
    kashshaf_2_179: "https://islamqa.info/ar/answers/99381",
    kashshaf_2_234: "https://islamqa.info/ar/answers/221758",
    mughni_2_633: "https://islamqa.info/ar/answers/109896",
    combining_nisab_not_hawl: "https://islamqa.info/ar/answers/537539",
    kafi_combining: "https://islamqa.info/ar/answers/144734",
    mughni_2_336: "https://islamqa.info/ar/answers/93126",
    zad_shinqiti_urud: "https://audio.islamweb.net/audio/lectures/fulltext/339996",
    rawd_211: "https://islamqa.info/ar/answers/285339",
    mughni_2_495: "https://islamqa.info/ar/answers/156121",
    mughni_2_504: "https://islamqa.info/ar/answers/365421",
    pure_content: "https://islamqa.info/ar/answers/193553",
    zakat_al_athman: "https://usul.ai/t/zakat-al-athman/21"
  }.freeze

  # The Hanbali source for each rule (hanbali.md §1–§2). Rules on modern assets
  # with no classical text (deposits, retirement, long-term shares, crypto)
  # have none, so the page shows "No source" instead of a borrowed citation.
  RULE_SOURCES = {
    cash_deposit: :hawashi_quaymi,
    shares_for_trade: :mughni_2_336,
    gold_market_value: :hawashi_quaymi,
    trade_intent_inherited: :mughni_2_336,
    trade_intent_ended: :zad_shinqiti_urud,
    trade_goods: :mughni_2_336,
    trade_goods_gift: :zad_shinqiti_urud,
    residence: :mughni_2_336,
    agricultural_land: :mughni_2_336,
    rental_property: :mughni_2_336,
    property_personal_use: :mughni_2_336,
    vehicle_personal_use: :mughni_2_336,
    gold_savings: :hawashi_quaymi,
    hoarded_jewelry: :umdat_mushayqih,
    silver_savings: :hawashi_quaymi,
    worn_jewelry: :kashshaf_2_234,
    collectibles: :mughni_2_336,
    receivable_solvent: :al_jaziri_hanbali_receivables,
    receivable_insolvent: :al_jaziri_hanbali_receivables,
    trade_inventory: :zad_shinqiti_urud,
    liability_deducted: :zad_mushayqih
  }.freeze

  def key = "hanbali"

  # Every category, trade goods included, must stay at or above nisab every
  # day of the hawl (D-06, D-07: Kashshaf 2/179; al-Rawd p. 211).
  def nisab_rule(_category) = :every_day

  # Debts are deducted, due now or deferred, kaffara included (D-08, D-09).
  def deduct_debts? = true

  # Cash, gold, silver, trade and shares are combined to reach the nisab:
  # gold and silver by parts, the rest by value (D-12, D-13).
  def combined_nisab? = true

  # Exchanging one money kind for another keeps its hawl (D-45).
  def pooled_lots? = true

  # Cash nisab: the lower of the two, "better for the poor" (D-05).
  def default_nisab_basis = "lowest"
  def nisab_bases = %w[lowest gold silver]

  # With the "lowest" basis and only one price entered, that price is used;
  # the page asks for both (hanbali.md §4).
  def money_nisab(basis:, gold_price_per_gram:, silver_price_per_gram:)
    return super unless basis.to_s == "lowest"

    [
      gold_price_per_gram && GOLD_NISAB_GRAMS * gold_price_per_gram.to_d,
      silver_price_per_gram && SILVER_NISAB_GRAMS * silver_price_per_gram.to_d
    ].compact.min
  end

  # D-13: gold_g / 85 + silver_g / 595 + money / cash nisab. The nisab is met
  # when the parts reach 1.
  def nisab_parts(gold_grams:, silver_grams:, money:, money_nisab:)
    return nil unless money_nisab&.positive?

    gold_grams.to_d / GOLD_NISAB_GRAMS + silver_grams.to_d / SILVER_NISAB_GRAMS + money.to_d / money_nisab.to_d
  end

  def ruling_for(account, setting, date: Date.current)
    case account.accountable_type
    when "CreditCard", "Loan", "OtherLiability" then ruling(nil, 0, :liability_deducted, nil)
    else super
    end
  end

  private
    # Trade goods need ownership "by his own act" with trade intent (D-31,
    # D-32): a purchase or an accepted gift. A blank method counts as a
    # purchase, as for Shafi'i.
    def purchased?(setting)
      setting.acquisition_method != "inheritance"
    end

    def trade_intent_ruling(setting, date, default:)
      result = super
      return result unless setting&.intent == "trade"

      case result.rule_key
      when :trade_intent_without_purchase
        ruling(nil, 0, :trade_intent_inherited, nil)
      when :trade_goods
        setting.acquisition_method == "gift" ? ruling(:trade, result.percent, :trade_goods_gift, nil) : result
      else
        result
      end
    end

    def ruling(category, percent, rule_key, _source_key, notes = [])
      notes += [ :may_pay_on_collection ] if rule_key == :receivable_solvent
      super(category, percent, rule_key, RULE_SOURCES[rule_key], notes)
    end
end
