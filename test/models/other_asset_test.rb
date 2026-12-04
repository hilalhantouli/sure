require "test_helper"

class OtherAssetTest < ActiveSupport::TestCase
  test "offers the zakat-relevant subtypes" do
    assert_equal %w[gold_savings silver_savings worn_jewelry hoarded_jewelry collectibles receivable inventory],
                 OtherAsset::SUBTYPES.keys
  end

  test "subtype labels come from the locale file" do
    assert_equal "Jewelry (worn)", OtherAsset.long_subtype_label_for("worn_jewelry")
    assert_equal "Receivable", OtherAsset.short_subtype_label_for("receivable")
  end

  test "a blank subtype is allowed" do
    assert_nil other_assets(:one).subtype
    assert accounts(:other_asset).valid?
  end
end
