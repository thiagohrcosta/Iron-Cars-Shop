module PagesHelper
  YEAR_FLOORS = [ 2024, 2022, 2020, 2015, 2010, 2000 ].freeze
  PRICE_CEILINGS = [ 10_000, 20_000, 40_000, 60_000, 100_000 ].freeze

  def year_options
    YEAR_FLOORS.map { |year| [ "#{year} or newer", year ] }
  end

  def price_options
    PRICE_CEILINGS.map { |price| [ "Up to #{number_to_currency(price, precision: 0)}", price ] }
  end
end
