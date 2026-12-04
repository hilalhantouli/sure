require "test_helper"

class OtherAssetsControllerTest < ActionDispatch::IntegrationTest
  include AccountableResourceInterfaceTest

  setup do
    sign_in @user = users(:family_admin)
    @account = accounts(:other_asset)
  end

  test "new form offers the asset type select" do
    get new_other_asset_path
    assert_response :success
    assert_select "select[name='account[subtype]'] option[value='worn_jewelry']"
  end

  test "creates an other asset with a subtype" do
    assert_difference -> { Account.count } do
      post other_assets_path, params: {
        account: {
          name: "Gold coins",
          balance: 5000,
          currency: "USD",
          subtype: "gold_savings",
          accountable_type: "OtherAsset"
        }
      }
    end

    assert_equal "gold_savings", Account.order(:created_at).last.subtype
  end

  test "updates the subtype" do
    patch other_asset_path(@account), params: {
      account: { name: @account.name, subtype: "worn_jewelry" }
    }

    assert_equal "worn_jewelry", @account.reload.subtype
  end
end
