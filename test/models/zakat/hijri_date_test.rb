require "test_helper"

class Zakat::HijriDateTest < ActiveSupport::TestCase
  test "1 Ramadan 1447 is 18 February 2026" do
    assert_equal Date.new(2026, 2, 18), Zakat::HijriDate.new(1447, 9, 1).to_date
    hijri = Zakat::HijriDate.from_date(Date.new(2026, 2, 18))
    assert_equal [ 1447, 9, 1 ], [ hijri.year, hijri.month, hijri.day ]
  end

  test "1 Muharram 1447 is 27 June 2025" do
    assert_equal Date.new(2025, 6, 27), Zakat::HijriDate.new(1447, 1, 1).to_date
    assert_equal Zakat::HijriDate.new(1447, 1, 1), Zakat::HijriDate.from_date(Date.new(2025, 6, 27))
  end

  test "round trip Gregorian to Hijri and back is the identity" do
    (Date.new(2020, 1, 1)..Date.new(2030, 12, 31)).each do |date|
      assert_equal date, Zakat::HijriDate.from_date(date).to_date
    end
  end

  test "leap years follow the 30-year cycle" do
    leap = (1..30).select { |year| Zakat::HijriDate.leap_year?(year) }
    assert_equal [ 2, 5, 7, 10, 13, 16, 18, 21, 24, 26, 29 ], leap
    assert_equal 355, Zakat::HijriDate.new(1448, 1, 1).to_date - Zakat::HijriDate.new(1447, 1, 1).to_date if Zakat::HijriDate.leap_year?(1447)
    assert_equal 354, Zakat::HijriDate.new(1447, 1, 1).to_date - Zakat::HijriDate.new(1446, 1, 1).to_date unless Zakat::HijriDate.leap_year?(1446)
  end

  test "anniversary is the same Hijri day one year later" do
    start = Date.new(2025, 6, 27)
    assert_equal Zakat::HijriDate.new(1448, 1, 1).to_date, Zakat::HijriDate.anniversary(start)
    assert_includes [ 354, 355 ], Zakat::HijriDate.anniversary(start) - start
  end

  test "30 Dhu al-Hijjah of a leap year falls back to the 29th next year" do
    leap_year = (1440..1460).find { |year| Zakat::HijriDate.leap_year?(year) && !Zakat::HijriDate.leap_year?(year + 1) }
    start = Zakat::HijriDate.new(leap_year, 12, 30).to_date

    assert_equal Zakat::HijriDate.new(leap_year + 1, 12, 29).to_date, Zakat::HijriDate.anniversary(start)
  end

  test "shift_years goes back whole Hijri years" do
    today = Date.new(2026, 12, 4)
    hijri = Zakat::HijriDate.from_date(today)
    back = Zakat::HijriDate.from_date(Zakat::HijriDate.shift_years(today, -3))

    assert_equal [ hijri.year - 3, hijri.month, hijri.day ], [ back.year, back.month, back.day ]
  end

  test "formats with English month names" do
    assert_equal "1 Ramadan 1447 AH", Zakat::HijriDate.new(1447, 9, 1).to_s
    assert_equal "14 Sha'ban 1448 AH", Zakat::HijriDate.new(1448, 8, 14).to_s
  end

  test "rejects a day that does not exist" do
    assert_raises(ArgumentError) { Zakat::HijriDate.new(1447, 2, 30) }
    assert_raises(ArgumentError) { Zakat::HijriDate.new(1447, 13, 1) }
  end
end
