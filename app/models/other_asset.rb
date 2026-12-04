class OtherAsset < ApplicationRecord
  include Accountable

  # The subtype drives the zakat ruling (spec §4.7). A blank subtype stays
  # exempt from zakat until the user picks one.
  SUBTYPES = {
    "gold_savings" => { short: "Gold", long: "Gold Savings (bars, coins)" },
    "silver_savings" => { short: "Silver", long: "Silver Savings" },
    "worn_jewelry" => { short: "Worn Jewelry", long: "Jewelry (worn)" },
    "hoarded_jewelry" => { short: "Stored Jewelry", long: "Jewelry (stored or kept as savings)" },
    "collectibles" => { short: "Collectibles", long: "Collectibles" },
    "receivable" => { short: "Receivable", long: "Money Owed to Me" },
    "inventory" => { short: "Inventory", long: "Trade Inventory" }
  }.freeze

  class << self
    def color
      "#12B76A"
    end

    def icon
      "plus"
    end

    def classification
      "asset"
    end
  end
end
