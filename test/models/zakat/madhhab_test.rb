require "test_helper"

class Zakat::MadhhabTest < ActiveSupport::TestCase
  test "returns the Shafi'i rules for shafii" do
    assert_instance_of Zakat::Madhhab::Shafii, Zakat::Madhhab.for("shafii")
    assert_instance_of Zakat::Madhhab::Shafii, Zakat::Madhhab.for(:shafii)
  end

  test "every madhhab a profile accepts has rules" do
    ZakatProfile::MADHHABS.each do |name|
      assert_equal name, Zakat::Madhhab.for(name).key
    end
  end

  test "raises for an unknown madhhab" do
    assert_raises(Zakat::Madhhab::UnknownMadhhabError) { Zakat::Madhhab.for("hanafi") }
    assert_raises(Zakat::Madhhab::UnknownMadhhabError) { Zakat::Madhhab.for(nil) }
  end
end
