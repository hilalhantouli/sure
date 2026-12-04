# Per-account zakat inputs (spec §5). Every column is optional; blank means
# "use the madhhab default" for that account type.
class ZakatAccountSetting < ApplicationRecord
  INTENTS = %w[trade long_term personal].freeze
  NEW_INTENTS = %w[trade personal].freeze
  ACQUISITION_METHODS = %w[purchase inheritance gift].freeze
  DEBTOR_STATUSES = %w[solvent insolvent].freeze
  KARATS = [ 24, 22, 21, 18, 14 ].freeze

  belongs_to :zakat_profile
  belongs_to :account

  validates :account_id, uniqueness: { scope: :zakat_profile_id }
  validates :intent, inclusion: { in: INTENTS }, allow_nil: true
  validates :new_intent, inclusion: { in: NEW_INTENTS }, allow_nil: true
  validates :acquisition_method, inclusion: { in: ACQUISITION_METHODS }, allow_nil: true
  validates :debtor_status, inclusion: { in: DEBTOR_STATUSES }, allow_nil: true
  validates :zakatable_percent, :company_zakatable_percent,
            numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }, allow_nil: true
  validates :weight_grams, numericality: { greater_than: 0 }, allow_nil: true
  validates :karat, inclusion: { in: KARATS }, allow_nil: true
  # Silver purity is per mille (999 = pure).
  validates :purity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 1000 }, allow_nil: true
  validates :new_intent, presence: true, if: -> { intent_changed_on.present? }
  validate :account_in_users_finances

  private
    # A user may only set zakat inputs on accounts that count in their own finances.
    def account_in_users_finances
      return if account_id.blank? || zakat_profile.nil?
      return if zakat_profile.user.finance_accounts.exists?(id: account_id)

      errors.add(:account, :invalid)
    end
end
