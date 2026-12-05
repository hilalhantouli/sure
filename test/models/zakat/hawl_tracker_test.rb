require "test_helper"

class Zakat::HawlTrackerTest < ActiveSupport::TestCase
  NISAB = 1000

  setup do
    @today = Date.new(2026, 12, 4)
    @dates = ((@today - 799)..@today).to_a
  end

  test "below nisab today means no hawl and no zakat" do
    outcome = track(values: [ 5000 ] * 799 + [ 999 ])

    assert_equal :below_nisab, outcome.status
    assert_nil outcome.hawl_start
    assert_empty outcome.lots
  end

  test "reaching the nisab exactly is enough" do
    outcome = track(values: [ NISAB ] * 800)

    assert_equal :due, outcome.status
    assert_equal @dates.first, outcome.hawl_start
  end

  test "above nisab all window: the hawl starts at the window start and the lot is due" do
    outcome = track(values: [ 2000 ] * 800, flows: [ 0 ] * 800)

    assert_equal :due, outcome.status
    assert_equal @dates.first, outcome.hawl_start
    assert_equal Zakat::HijriDate.anniversary(@dates.first), outcome.due_date
    assert_equal [ 2000 ], outcome.lots.map(&:amount)
  end

  test "hawl break: one day below nisab mid-year restarts the hawl the next day" do
    values = [ 2000 ] * 800
    values[500] = 999
    outcome = track(values: values)

    assert_equal @dates[501], outcome.hawl_start
    assert_equal Zakat::HijriDate.anniversary(@dates[501]), outcome.due_date
    assert_equal :in_hawl, outcome.status
    assert outcome.lots.none? { |lot| lot.matured?(@today) }
  end

  test "a break after the user's own hawl start is reported" do
    values = [ 2000 ] * 800
    values[600] = 10
    outcome = track(values: values, hawl_start_date: @dates[100])

    assert_equal @dates[600], outcome.broke_on
    assert_equal @dates[601], outcome.hawl_start
  end

  test "the user's hawl start is used when no break followed it" do
    values = [ 2000 ] * 800
    values[50] = 10
    outcome = track(values: values, hawl_start_date: @dates[100])

    assert_nil outcome.broke_on
    assert_equal @dates[100], outcome.hawl_start
  end

  test "salary mid-year gets its own lot and due date" do
    values = [ 2000 ] * 400 + [ 2500 ] * 400
    flows = [ 0 ] * 800
    flows[400] = 500
    outcome = track(values: values, flows: flows, hawl_start_date: @dates[300])

    assert_equal [ @dates[300], @dates[400] ], outcome.lots.map(&:start_date)
    assert_equal [ 2000, 500 ], outcome.lots.map(&:amount)
    assert_equal Zakat::HijriDate.anniversary(@dates[400]), outcome.lots.last.due_date
  end

  test "a withdrawal takes from the newest lot first" do
    values = [ 2000 ] * 400 + [ 2500 ] * 100 + [ 2200 ] * 300
    flows = [ 0 ] * 800
    flows[400] = 500
    flows[500] = -300
    outcome = track(values: values, flows: flows, hawl_start_date: @dates[300])

    assert_equal [ 2000, 200 ], outcome.lots.map(&:amount)
  end

  test "a withdrawal larger than the newest lot moves on to the older one" do
    values = [ 3000 ] * 400 + [ 3500 ] * 100 + [ 2800 ] * 300
    flows = [ 0 ] * 800
    flows[400] = 500
    flows[500] = -700
    outcome = track(values: values, flows: flows, hawl_start_date: @dates[300])

    assert_equal [ @dates[300] ], outcome.lots.map(&:start_date)
    assert_equal [ 2800 ], outcome.lots.map(&:amount)
  end

  test "market moves are spread over the lots by size" do
    values = [ 3000 ] * 400 + [ 4000 ] * 100 + [ 4400 ] * 300
    flows = [ 0 ] * 800
    flows[400] = 1000
    outcome = track(values: values, flows: flows, hawl_start_date: @dates[300])

    assert_equal [ 3300, 1100 ], outcome.lots.map(&:amount)
  end

  test "a transfer inside the category nets to zero and opens no lot" do
    flows = [ 0 ] * 800
    outcome = track(values: [ 2000 ] * 800, flows: flows, hawl_start_date: @dates[300])

    assert_equal 1, outcome.lots.size
  end

  test "only matured lots are due" do
    values = [ 2000 ] * 790 + [ 2500 ] * 10
    flows = [ 0 ] * 800
    flows[790] = 500
    outcome = track(values: values, flows: flows, hawl_start_date: @dates[100])

    assert_equal [ true, false ], outcome.lots.map { |lot| lot.matured?(@today) }
  end

  test "trade: below nisab mid-year but above at the hawl end is due" do
    start = @dates[200]
    due_index = @dates.index(Zakat::HijriDate.anniversary(start))
    values = [ 0 ] * 200 + [ 1500 ] * 600
    (300..400).each { |i| values[i] = 100 }
    values[due_index] = 1200
    outcome = track(values: values, rule: :end_of_hawl)

    assert_equal :due, outcome.status
    assert_equal start, outcome.hawl_start
    assert_equal 1200, outcome.value_at_due
  end

  test "trade: below nisab on the due date is not due and a new hawl starts the next day" do
    start = @dates[200]
    due_date = Zakat::HijriDate.anniversary(start)
    values = [ 0 ] * 200 + [ 1500 ] * 600
    values[@dates.index(due_date)] = 999
    outcome = track(values: values, rule: :end_of_hawl)

    assert_equal :in_hawl, outcome.status
    assert_equal due_date + 1, outcome.hawl_start
  end

  test "trade: stock sold after its due date stays due" do
    start = @dates[200]
    due_index = @dates.index(Zakat::HijriDate.anniversary(start))
    values = [ 0 ] * 200 + [ 1500 ] * 600
    (due_index + 5...800).each { |i| values[i] = 0 }
    outcome = track(values: values, rule: :end_of_hawl)

    assert_equal :due, outcome.status
    assert_equal 1500, outcome.value_at_due
  end

  test "trade: no stock today means no hawl" do
    assert_equal :empty, track(values: [ 0 ] * 600 + [ 1500 ] * 199 + [ 0 ], rule: :end_of_hawl).status
  end

  test "missing price means no nisab check" do
    assert_equal :price_missing, Zakat::HawlTracker.new(dates: @dates, values: [ 1 ] * 800, nisab: nil, rule: :every_day).outcome.status
  end

  private
    def track(values:, flows: nil, rule: :every_day, hawl_start_date: nil)
      Zakat::HawlTracker.new(dates: @dates, values: values, flows: flows, nisab: NISAB, rule: rule, hawl_start_date: hawl_start_date).outcome
    end
end
