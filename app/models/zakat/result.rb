# What the zakat page shows, computed on read (spec §6.8). Amounts are in the
# family currency.
Zakat::Result = Data.define(
  :currency, :today, :due, :paid, :remaining, :advance_credit, :early_payment,
  :money_nisab, :categories, :line_items, :liabilities, :alerts, :monthly
) do
  def category(key)
    categories.find { |category| category.key == key.to_sym }
  end

  def nearest_due_date
    categories.flat_map { |category| category.lots.map(&:due_date) + [ category.due_date ] }
      .compact.select { |date| date >= today }.min
  end
end

class Zakat::Result
  # One zakat category. `nisab` and `wealth_today` are grams for gold and
  # silver and money otherwise; `value_today` is always money.
  Category = Data.define(
    :key, :unit, :nisab, :nisab_rule, :wealth_today, :value_today, :status,
    :hawl_start, :due_date, :broke_on, :lots, :due, :value_at_due
  ) do
    def due_date_hijri
      due_date && Zakat::HijriDate.from_date(due_date)
    end

    def hawl_start_hijri
      hawl_start && Zakat::HijriDate.from_date(hawl_start)
    end

    def meets_nisab?
      nisab.present? && wealth_today >= nisab
    end

    def short_of_nisab
      return 0.to_d if nisab.nil? || meets_nisab?

      nisab - wealth_today
    end

    def upcoming_lots(today)
      lots.reject { |lot| lot.matured?(today) }
    end
  end

  Alert = Data.define(:key, :params) do
    def initialize(key:, params: {})
      super(key: key.to_sym, params: params.freeze)
    end
  end

  # One month of the breakdown: wealth at month end per category (money),
  # zakat on lots that mature in the month (estimated at today's value), and
  # the Zakat category payments in the month.
  Month = Data.define(:month, :wealth, :due, :paid)
end
