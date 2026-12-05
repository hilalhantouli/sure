# One per user: zakat is owed by each person, not by the family as a whole.
class ZakatProfile < ApplicationRecord
  MADHHABS = %w[shafii hanbali].freeze
  NISAB_BASES = %w[gold silver lowest].freeze

  belongs_to :user
  has_many :account_settings, class_name: "ZakatAccountSetting", inverse_of: :zakat_profile, dependent: :destroy

  # Switching madhhab without picking a basis takes the new madhhab's default
  # (gold for Shafi'i, lowest for Hanbali).
  before_validation :apply_madhhab_default_basis, if: -> { madhhab_changed? && !nisab_basis_changed? && madhhab.in?(MADHHABS) }

  validates :user_id, uniqueness: true
  validates :madhhab, inclusion: { in: MADHHABS }
  validates :nisab_basis, inclusion: { in: NISAB_BASES }
  validate :nisab_basis_allowed_by_madhhab
  validates :gold_price_per_gram, :silver_price_per_gram, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  # Prices are entered in this currency; without one they are read as the family currency.
  def effective_price_currency
    price_currency.presence || user.family.currency
  end

  def madhhab_rules
    Zakat::Madhhab.for(madhhab)
  end

  private
    def apply_madhhab_default_basis
      self.nisab_basis = madhhab_rules.default_nisab_basis
    end

    def nisab_basis_allowed_by_madhhab
      return unless madhhab.in?(MADHHABS) && nisab_basis.in?(NISAB_BASES)

      errors.add(:nisab_basis, :inclusion, value: nisab_basis) unless nisab_basis.in?(madhhab_rules.nisab_bases)
    end
end
