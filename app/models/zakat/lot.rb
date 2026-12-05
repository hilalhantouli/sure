# Money that entered one category on one day and has its own hawl (spec §6.4).
# Amount is today's value in the family currency, or for gold and silver the
# account's value today. `account` is set only for gold and silver lots.
Zakat::Lot = Data.define(:start_date, :amount, :due_date, :account) do
  def initialize(start_date:, amount:, due_date: Zakat::HijriDate.anniversary(start_date), account: nil)
    super(start_date: start_date, amount: amount.to_d, due_date: due_date, account: account)
  end

  def matured?(today)
    due_date <= today
  end

  def due_date_hijri
    Zakat::HijriDate.from_date(due_date)
  end
end
