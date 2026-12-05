# Entry point of the zakat engine (spec §6). Computed on read from daily
# balances, settings and Zakat category payments; nothing is stored.
#
#   Zakat::Calculator.new(user: Current.user).result
class Zakat::Calculator
  CATEGORIES = %i[cash gold silver trade shares].freeze
  METALS = %i[gold silver].freeze
  WINDOW_HIJRI_YEARS = 3
  MONTHS = 12

  attr_reader :user, :profile, :today

  def initialize(user:, profile: nil, today: Date.current)
    @user = user
    @profile = profile || user.zakat_profile || ZakatProfile.new(user: user)
    @today = today
  end

  def result
    @result ||= begin
      categories = build_categories
      due = categories.sum(0.to_d, &:due)
      paid = paid_between(paid_from(categories), today)

      Zakat::Result.new(
        currency: currency,
        today: today,
        due: due,
        paid: paid,
        remaining: [ due - paid, 0 ].max,
        advance_credit: [ paid - due, 0 ].max,
        early_payment: categories.select(&:meets_nisab?).sum(0.to_d) { |category| madhhab.rate * category.value_today },
        money_nisab: money_nisab,
        categories: categories,
        line_items: line_items,
        liabilities: liabilities,
        alerts: alerts(categories),
        monthly: monthly(categories)
      )
    end
  end

  private
    def madhhab
      @madhhab ||= Zakat::Madhhab.for(profile.madhhab)
    end

    def currency
      user.family.currency
    end

    def dates
      @dates ||= (Zakat::HijriDate.shift_years(today, -WINDOW_HIJRI_YEARS)..today).to_a
    end

    def converter
      @converter ||= Zakat::CurrencyConverter.new(to: currency, window: dates.first..today)
    end

    # Disabled, draft and pending-deletion accounts are left out; accounts
    # excluded from reports still count, because zakat is not a report.
    def accounts
      @accounts ||= user.finance_accounts.where(status: "active").includes(:accountable).order(:name).to_a
    end

    def settings
      @settings ||= profile.persisted? ? profile.account_settings.index_by(&:account_id) : {}
    end

    def ruling(account)
      @rulings ||= {}
      @rulings[account.id] ||= madhhab.ruling_for(account, settings[account.id], date: today)
    end

    def assets
      accounts.select(&:asset?)
    end

    def members(key)
      assets.select { |account| ruling(account).category == key }
    end

    # --- Prices and nisab ---------------------------------------------------

    def price_per_gram(metal)
      price = profile.public_send("#{metal}_price_per_gram")
      rate = price && converter.rate(profile.effective_price_currency, today)
      price && rate && price.to_d * rate
    end

    def money_nisab
      return @money_nisab if defined?(@money_nisab)

      @money_nisab = madhhab.money_nisab(
        basis: profile.nisab_basis,
        gold_price_per_gram: price_per_gram(:gold),
        silver_price_per_gram: price_per_gram(:silver)
      )
    end

    # --- Daily series -------------------------------------------------------

    # Native-currency balance and flow per account per day, from one query
    # over the window plus one for the last balance before it.
    def native_series
      @native_series ||= begin
        ids = accounts.map(&:id)
        scope = Balance.joins(:account).where(account_id: ids).where("balances.currency = accounts.currency")
        seeds = scope.where(balances: { date: ...dates.first })
          .select("DISTINCT ON (balances.account_id) balances.account_id, balances.end_balance")
          .order("balances.account_id, balances.date DESC")
          .to_a.to_h { |row| [ row.account_id, row.end_balance.to_d ] }
        rows = scope.where(balances: { date: dates.first..today })
          .pluck("balances.account_id", "balances.date", "balances.end_balance", "balances.net_market_flows",
                 "balances.cash_adjustments", "balances.non_cash_adjustments")
          .group_by(&:first)

        accounts.to_h { |account| [ account.id, series_for(rows[account.id] || [], seeds[account.id] || 0.to_d) ] }
      end
    end

    # A day without a row carries the previous balance; before the first row
    # the balance is 0. Money in or out is the change less market moves and
    # balance updates (manual value changes count as market moves).
    def series_for(rows, seed)
      by_date = rows.index_by(&:second)
      previous = seed
      values = []
      flows = []

      dates.each do |date|
        row = by_date[date]
        if row
          balance = row[2].to_d
          flow = balance - previous - row[3].to_d - row[4].to_d - row[5].to_d
          # Across a negative balance only the visible change counts as money.
          flow = [ balance, 0 ].max - [ previous, 0 ].max if balance.negative? || previous.negative?
          flows << flow
          values << balance
          previous = balance
        else
          flows << 0.to_d
          values << previous
        end
      end

      { values: values, flows: flows }
    end

    def fx_rates(account)
      @fx_rates ||= {}
      @fx_rates[account.id] ||= dates.map { |date| converter.rate(account.currency, date) }
    end

    def fx_missing?(account)
      fx_rates(account).last.nil?
    end

    # Percent per day; it only varies for property and vehicles whose intent
    # changed (spec §4.6).
    def percents(account)
      setting = settings[account.id]
      if setting&.intent_changed_on.present?
        dates.map { |date| madhhab.percent_for(account, setting, date) / 100 }
      else
        [ ruling(account).percent / 100 ] * dates.size
      end
    end

    # Value and flow of one account in the family currency, after its percent.
    def money_series(account)
      @money_series ||= {}
      @money_series[account.id] ||= begin
        native = native_series[account.id]
        rates = fx_rates(account)
        pcts = percents(account)

        values = dates.each_index.map do |i|
          rates[i] ? [ native[:values][i], 0 ].max * rates[i] * pcts[i] : 0.to_d
        end
        flows = dates.each_index.map do |i|
          rates[i] ? native[:flows][i] * rates[i] * pcts[i] : 0.to_d
        end
        { values: values, flows: flows }
      end
    end

    # Pure grams per day: the weight from the settings on days the account
    # holds a positive balance, or its money value at today's metal price when
    # no weight was entered.
    def gram_series(account, metal)
      grams = madhhab.pure_grams(account, settings[account.id])
      return native_series[account.id][:values].map { |value| value.positive? ? grams : 0.to_d } if grams

      price = price_per_gram(metal)
      return nil unless price&.positive?

      money_series(account)[:values].map { |value| value / price }
    end

    def sum_series(series)
      return [ 0.to_d ] * dates.size if series.empty?

      series.transpose.map(&:sum)
    end

    # --- Categories ---------------------------------------------------------

    def build_categories
      CATEGORIES.filter_map do |key|
        members = members(key)
        next if members.empty?

        METALS.include?(key) ? metal_category(key, members) : money_category(key, members)
      end
    end

    def money_category(key, members)
      values = sum_series(members.map { |account| money_series(account)[:values] })
      rule = madhhab.nisab_rule(key)
      flows = sum_series(members.map { |account| money_series(account)[:flows] }) if rule == :every_day && madhhab.lots?

      outcome = Zakat::HawlTracker.new(
        dates: dates, values: values, flows: flows, nisab: money_nisab, rule: rule,
        hawl_start_date: rule == :every_day ? profile.hawl_start_date : nil
      ).outcome

      due = if rule == :end_of_hawl
        outcome.status == :due ? madhhab.rate * outcome.value_at_due : 0.to_d
      else
        madhhab.rate * outcome.lots.select { |lot| lot.matured?(today) }.sum(0.to_d, &:amount)
      end

      build_category(key, :money, money_nisab, values.last, values.last, outcome, due)
    end

    def metal_category(key, members)
      gram_series = members.map { |account| gram_series(account, key) }
      return price_missing_category(key, members) if gram_series.any?(&:nil?)

      grams = sum_series(gram_series)
      nisab = madhhab.nisab_grams(key)
      outcome = Zakat::HawlTracker.new(
        dates: dates, values: grams, nisab: nisab, rule: madhhab.nisab_rule(key), hawl_start_date: profile.hawl_start_date
      ).outcome

      lots = outcome.hawl_start ? metal_lots(members, outcome.hawl_start) : []
      due = madhhab.rate * lots.select { |lot| lot.matured?(today) }.sum(0.to_d, &:amount)
      value_today = members.sum(0.to_d) { |account| money_series(account)[:values].last }

      build_category(key, :grams, nisab, grams.last, value_today, outcome.with(lots: lots), due)
    end

    # Gold and silver: one lot per account, from its first day with a positive
    # balance in its latest run, or the hawl start if that is later.
    def metal_lots(members, hawl_start)
      members.filter_map do |account|
        values = money_series(account)[:values]
        next unless values.last.positive?

        last_empty = values.rindex { |value| value <= 0 }
        first_positive = dates[last_empty ? last_empty + 1 : 0]
        Zakat::Lot.new(start_date: [ first_positive, hawl_start ].max, amount: values.last, account: account)
      end
    end

    def price_missing_category(key, members)
      value_today = members.sum(0.to_d) { |account| money_series(account)[:values].last }
      outcome = Zakat::HawlTracker::Outcome.new(status: :price_missing)
      build_category(key, :grams, madhhab.nisab_grams(key), 0.to_d, value_today, outcome, 0.to_d)
    end

    def build_category(key, unit, nisab, wealth_today, value_today, outcome, due)
      Zakat::Result::Category.new(
        key: key, unit: unit, nisab: nisab, nisab_rule: madhhab.nisab_rule(key),
        wealth_today: wealth_today, value_today: value_today, status: outcome.status,
        hawl_start: outcome.hawl_start, due_date: outcome.due_date, broke_on: outcome.broke_on,
        lots: outcome.lots, due: due, value_at_due: outcome.value_at_due
      )
    end

    # --- Explanation table --------------------------------------------------

    def line_items
      assets.map { |account| line_item(account) }
    end

    def liabilities
      accounts.select(&:liability?).map { |account| line_item(account) }
    end

    def line_item(account)
      ruling = ruling(account)
      balance = native_series[account.id][:values].last
      fx_rate = fx_rates(account).last
      notes = ruling.notes.dup
      notes << :negative_balance if balance.negative? && account.asset?
      notes << :fx_missing if fx_rate.nil?

      Zakat::LineItem.new(
        account: account, balance: balance, currency: account.currency, fx_rate: fx_rate,
        category: ruling.category, rule_key: ruling.rule_key, percent: ruling.percent,
        zakatable_amount: account.asset? ? money_series(account)[:values].last : 0.to_d,
        source_key: ruling.source_key, notes: notes.freeze,
        grams: METALS.include?(ruling.category) ? madhhab.pure_grams(account, settings[account.id]) : nil
      )
    end

    # --- Paid ---------------------------------------------------------------

    # Payments count from the earliest open hawl start, or for one Hijri year
    # back when no hawl is running.
    def paid_from(categories)
      categories.filter_map(&:hawl_start).min || Zakat::HijriDate.shift_years(today, -1)
    end

    def payments
      @payments ||= begin
        category_ids = user.family.categories.zakat.select(:id)
        Entry.where(account_id: user.finance_accounts.select(:id), entryable_type: "Transaction", excluded: false)
          .where(entryable_id: Transaction.where(category_id: category_ids).select(:id))
          .where(date: dates.first..today)
          .pluck(:date, :amount, :currency)
          .map { |date, amount, entry_currency| [ date, amount.to_d * (converter.rate(entry_currency, date) || 0) ] }
      end
    end

    def paid_between(from, to)
      payments.sum(0.to_d) { |date, amount| date.between?(from, to) ? amount : 0 }
    end

    # --- Alerts and monthly breakdown ---------------------------------------

    def alerts(categories)
      list = []
      list << Zakat::Result::Alert.new(key: :price_missing, params: { basis: profile.nisab_basis }) if money_nisab.nil?
      categories.each do |category|
        next unless category.broke_on

        list << Zakat::Result::Alert.new(key: :hawl_broke, params: { category: category.key, broke_on: category.broke_on, new_start: category.hawl_start })
      end
      (line_items + liabilities).each do |item|
        list << Zakat::Result::Alert.new(key: :negative_balance, params: { account: item.account }) if item.negative_balance?
        list << Zakat::Result::Alert.new(key: :fx_missing, params: { account: item.account }) if item.notes.include?(:fx_missing)
      end
      list
    end

    def monthly(categories)
      (0...MONTHS).map { |back| today.beginning_of_month << back }.reverse.map do |month|
        month_end = [ month.end_of_month, today ].min
        index = dates.index(month_end)
        wealth = categories.to_h do |category|
          [ category.key, members(category.key).sum(0.to_d) { |account| money_series(account)[:values][index] } ]
        end
        months = month..month.end_of_month
        due = categories.sum(0.to_d) do |category|
          lots = category.lots.select { |lot| months.cover?(lot.due_date) }.sum(0.to_d, &:amount)
          trade = category.nisab_rule == :end_of_hawl && category.status == :due && months.cover?(category.due_date) ? category.value_at_due : 0
          madhhab.rate * (lots + trade)
        end

        Zakat::Result::Month.new(month: month, wealth: wealth, due: due, paid: paid_between(month, month_end))
      end
    end
end
