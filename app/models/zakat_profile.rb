# One per user: zakat is owed by each person, not by the family as a whole.
class ZakatProfile < ApplicationRecord
  MADHHABS = %w[shafii].freeze
  NISAB_BASES = %w[gold silver].freeze

  belongs_to :user
  has_many :account_settings, class_name: "ZakatAccountSetting", inverse_of: :zakat_profile, dependent: :destroy

  validates :user_id, uniqueness: true
  validates :madhhab, inclusion: { in: MADHHABS }
  validates :nisab_basis, inclusion: { in: NISAB_BASES }
  validates :gold_price_per_gram, :silver_price_per_gram, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  # Prices are entered in this currency; without one they are read as the family currency.
  def effective_price_currency
    price_currency.presence || user.family.currency
  end
end
