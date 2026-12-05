# Finds the hawl (one lunar year of ownership) for one category from its daily
# wealth series, and splits that wealth into lots (spec §6.3–§6.4).
#
# `values` and `flows` are one entry per day of `dates` (contiguous days ending
# today). `values` is the category wealth W, in money or in pure grams; `flows`
# is the money that came in (positive) or went out (negative) that day, as
# opposed to price and FX moves. Without flows no lots are built (gold and
# silver get per-account lots from the calculator instead).
class Zakat::HawlTracker
  Outcome = Data.define(:status, :hawl_start, :due_date, :broke_on, :lots, :value_at_due) do
    def initialize(status:, hawl_start: nil, due_date: nil, broke_on: nil, lots: [], value_at_due: nil)
      super
    end
  end

  attr_reader :dates, :values, :flows, :nisab, :rule, :today, :hawl_start_date

  def initialize(dates:, values:, nisab:, rule:, flows: nil, hawl_start_date: nil)
    raise ArgumentError, "values and dates differ in length" unless values.size == dates.size
    raise ArgumentError, "flows and dates differ in length" if flows && flows.size != dates.size

    @dates = dates
    @values = values.map(&:to_d)
    @flows = flows&.map(&:to_d)
    @nisab = nisab&.to_d
    @rule = rule.to_sym
    @today = dates.last
    @hawl_start_date = hawl_start_date
  end

  def outcome
    @outcome ||= if nisab.nil?
      Outcome.new(status: :price_missing)
    elsif rule == :end_of_hawl
      end_of_hawl_outcome
    else
      every_day_outcome
    end
  end

  private
    # Cash, gold, silver and shares: one day below nisab breaks the hawl, and
    # the next hawl starts the day after the last day below.
    def every_day_outcome
      last_below = values.rindex { |value| value < nisab }
      return Outcome.new(status: :below_nisab, broke_on: last_below && dates[last_below]) if last_below == values.size - 1

      start_index = last_below ? last_below + 1 : 0
      broke_on = nil

      if hawl_start_date
        user_index = index_for(hawl_start_date)
        if user_index >= start_index
          start_index = user_index
        else
          broke_on = dates[last_below]
        end
      end

      start = dates[start_index]
      lots = flows ? build_lots(start_index) : []
      matured = flows ? lots.any? { |lot| lot.matured?(today) } : anniversary(start) <= today
      status = matured ? :due : :in_hawl

      Outcome.new(status: status, hawl_start: start, due_date: anniversary(start), broke_on: broke_on, lots: lots)
    end

    # Trade goods: a hawl runs from the first day with stock after a day with
    # none, and nisab is checked on the due date only. The day after a due date
    # starts the next hawl. The latest completed hawl stays due even if the
    # stock was sold after its due date.
    def end_of_hawl_outcome
      start = nil
      completed = nil

      dates.each_with_index do |date, index|
        if values[index] <= 0
          start = nil
          next
        end

        start ||= date
        next unless anniversary(start) == date

        completed = { start: start, due_date: date, value: values[index] }
        start = date + 1
      end

      if completed && completed[:value] >= nisab
        Outcome.new(status: :due, hawl_start: completed[:start], due_date: completed[:due_date], value_at_due: completed[:value])
      elsif values.last <= 0
        Outcome.new(status: :empty)
      else
        Outcome.new(status: :in_hawl, hawl_start: start, due_date: anniversary(start), value_at_due: completed&.dig(:value))
      end
    end

    # Day 0 is one lot. Each later day: money in opens a new lot, money out
    # takes from the newest lots first (an assumption that protects the hawl
    # of older money), and any other change (prices, FX) is spread over the
    # open lots by size. Transfers inside the category net to zero.
    def build_lots(start_index)
      lots = [ { start: dates[start_index], amount: values[start_index] } ]

      (start_index + 1...dates.size).each do |index|
        flow = flows[index]

        if flow.positive?
          lots << { start: dates[index], amount: flow }
        elsif flow.negative?
          take_newest_first(lots, -flow)
        end

        spread_market_move(lots, values[index] - lots.sum { |lot| lot[:amount] }, dates[index])
        lots.reject! { |lot| lot[:amount] <= 0 }
      end

      lots.map { |lot| Zakat::Lot.new(start_date: lot[:start], amount: lot[:amount]) }
    end

    def take_newest_first(lots, amount)
      lots.reverse_each do |lot|
        break if amount <= 0

        taken = [ lot[:amount], amount ].min
        lot[:amount] -= taken
        amount -= taken
      end
    end

    # The move is whatever is left once flows are applied, so the lots always
    # add up to the day's wealth.
    def spread_market_move(lots, move, date)
      return if move.zero?

      total = lots.sum { |lot| lot[:amount] }
      if total.positive?
        lots.each { |lot| lot[:amount] += move * lot[:amount] / total }
      elsif move.positive?
        lots << { start: date, amount: move }
      end
    end

    def index_for(date)
      (date - dates.first).to_i.clamp(0, dates.size - 1)
    end

    def anniversary(date)
      Zakat::HijriDate.anniversary(date)
    end
end
