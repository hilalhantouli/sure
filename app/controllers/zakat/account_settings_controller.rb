# Zakat inputs for one account. The id is the account's id; only accounts in
# the user's own finances can be found, so another member's unshared account
# is a 404.
class Zakat::AccountSettingsController < ApplicationController
  def update
    account = Current.user.finance_accounts.find(params[:id])
    profile = Current.user.zakat_profile || Current.user.create_zakat_profile!
    setting = profile.account_settings.find_or_initialize_by(account: account)

    if setting.update(setting_params)
      redirect_to zakat_path(anchor: "account_settings"), notice: t(".saved", account: account.name)
    else
      redirect_to zakat_path(anchor: "account_settings"), alert: setting.errors.full_messages.to_sentence
    end
  end

  private
    # Blank fields mean "use the default", so they are stored as nil.
    def setting_params
      params.require(:zakat_account_setting)
        .permit(:intent, :acquisition_method, :new_intent, :intent_changed_on, :withdrawable, :zakatable_percent,
                :company_zakatable_percent, :debtor_status, :weight_grams, :karat, :purity)
        .transform_values(&:presence)
    end
end
