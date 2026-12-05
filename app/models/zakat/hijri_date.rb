# Tabular (arithmetic) Islamic calendar, civil epoch (16 July 622 Julian),
# 30-year cycle with leap years 2, 5, 7, 10, 13, 16, 18, 21, 24, 26 and 29.
# It can differ by a day from moon sighting; docs/zakat.md lists that limit.
class Zakat::HijriDate
  include Comparable

  EPOCH_JD = 1948439
  MONTH_KEYS = %i[
    muharram safar rabi_al_awwal rabi_al_thani jumada_al_ula jumada_al_akhirah
    rajab shaban ramadan shawwal dhu_al_qidah dhu_al_hijjah
  ].freeze

  attr_reader :year, :month, :day

  class << self
    def from_date(date)
      jd = date.jd
      year = (30 * (jd - EPOCH_JD - 1) + 10646) / 10631
      month = [ 12, ((jd - (29 + jd_for(year, 1, 1))) / 29.5).ceil + 1 ].min
      new(year, month, jd - jd_for(year, month, 1) + 1)
    end

    def leap_year?(year)
      (14 + 11 * year) % 30 < 11
    end

    def month_length(year, month)
      return 30 if month.odd?
      return 30 if month == 12 && leap_year?(year)

      29
    end

    # The same Hijri day and month `years` later (or earlier), as a Gregorian
    # date. Day 30 of a month that has only 29 days that year becomes day 29.
    def shift_years(date, years)
      hijri = from_date(date)
      year = hijri.year + years
      new(year, hijri.month, [ hijri.day, month_length(year, hijri.month) ].min).to_date
    end

    # Hawl due date: one Hijri year after `date` (354 or 355 days).
    def anniversary(date)
      shift_years(date, 1)
    end

    def jd_for(year, month, day)
      day + (29.5 * (month - 1)).ceil + (year - 1) * 354 + (3 + 11 * year) / 30 + EPOCH_JD
    end
  end

  def initialize(year, month, day)
    raise ArgumentError, "invalid Hijri date #{year}-#{month}-#{day}" unless month.between?(1, 12) && day.between?(1, self.class.month_length(year, month))

    @year = year
    @month = month
    @day = day
  end

  def to_date
    Date.jd(self.class.jd_for(year, month, day))
  end

  def <=>(other)
    [ year, month, day ] <=> [ other.year, other.month, other.day ]
  end

  def month_name
    I18n.t("zakats.hijri_date.months.#{MONTH_KEYS[month - 1]}")
  end

  # "14 Sha'ban 1448 AH"
  def to_s
    I18n.t("zakats.hijri_date.format", day: day, month: month_name, year: year)
  end
end
