# One row of the "how we calculated it" table: one account and its ruling.
# `balance` is in the account currency; `zakatable_amount` is in the family
# currency after the zakatable percent; `grams` is pure metal, when known.
Zakat::LineItem = Data.define(
  :account, :balance, :currency, :fx_rate, :category, :rule_key, :percent,
  :zakatable_amount, :source_key, :notes, :grams
) do
  def liability?
    rule_key == :liability_not_deducted
  end

  def exempt?
    category.nil? || !percent.positive?
  end

  def negative_balance?
    notes.include?(:negative_balance)
  end
end
