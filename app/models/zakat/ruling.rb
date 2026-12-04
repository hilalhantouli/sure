# How one account is treated on one day: its zakat category (nil = exempt or
# liability), the share of its value that counts, and what explains it.
Zakat::Ruling = Data.define(:category, :percent, :rule_key, :source_key, :notes) do
  def initialize(category:, percent:, rule_key:, source_key:, notes: [])
    super(category: category&.to_sym, percent: percent.to_d, rule_key: rule_key.to_sym,
          source_key: source_key&.to_sym, notes: notes.map(&:to_sym).freeze)
  end

  def zakatable?
    category.present? && percent.positive?
  end
end
