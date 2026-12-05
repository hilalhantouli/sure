# Money that entered one category on one day and has its own hawl (spec §6.4).
# For an open lot, `amount` is today's value; for a completed hawl, it is the
# value on the due date. Amounts are in the family currency.
Zakat::Lot = Data.define(:start_date, :amount, :due_date) do
  def initialize(start_date:, amount:, due_date: Zakat::HijriDate.anniversary(start_date))
    super(start_date: start_date, amount: amount.to_d, due_date: due_date)
  end
  def matured?(today)
    due_date <= today
  end

  def due_date_hijri
    Zakat::HijriDate.from_date(due_date)
  end
end
