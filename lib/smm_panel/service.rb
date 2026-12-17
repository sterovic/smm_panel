# frozen_string_literal: true

module SmmPanel
  # A service the panel sells.
  #
  # @!attribute [r] id
  #   @return [Integer] the service ID used when placing an order
  # @!attribute [r] name
  #   @return [String]
  # @!attribute [r] type
  #   @return [String] the order type, which decides the parameters
  #     {Client#add_order} needs: "Default", "Package", "Custom Comments",
  #     "Poll", ...
  # @!attribute [r] category
  #   @return [String]
  # @!attribute [r] description
  #   @return [String, nil] nil when the panel sends none (JAP)
  # @!attribute [r] rate
  #   @return [BigDecimal] the price per 1,000 units, in the account currency
  # @!attribute [r] min
  #   @return [Integer] the smallest quantity that can be ordered
  # @!attribute [r] max
  #   @return [Integer] the largest quantity that can be ordered
  # @!attribute [r] dripfeed
  #   @return [Boolean, nil] nil when the panel does not say
  # @!attribute [r] refill
  #   @return [Boolean, nil] whether orders of this service can be refilled
  # @!attribute [r] cancel
  #   @return [Boolean, nil] whether orders of this service can be canceled
  # @!attribute [r] statistics
  #   @return [ServiceStatistics, nil] only when requested with
  #     include_stats: true from a panel that supports it (YTbot)
  # @!attribute [r] raw
  #   @return [Hash] the service exactly as the panel sent it, for fields
  #     this gem does not map
  class Service < Data.define(
    :id, :name, :type, :category, :description, :rate, :min, :max,
    :dripfeed, :refill, :cancel, :statistics, :raw
  )
    # @api private
    def self.from_api(attributes)
      statistics = attributes["statistics"]

      new(
        id: Coercion.integer(attributes["service"]),
        name: attributes["name"],
        type: attributes["type"],
        category: attributes["category"],
        description: attributes["description"],
        rate: Coercion.decimal(attributes["rate"]),
        min: Coercion.integer(attributes["min"]),
        max: Coercion.integer(attributes["max"]),
        dripfeed: Coercion.boolean(attributes["dripfeed"]),
        refill: Coercion.boolean(attributes["refill"]),
        cancel: Coercion.boolean(attributes["cancel"]),
        statistics: statistics.is_a?(Hash) ? ServiceStatistics.from_api(statistics) : nil,
        raw: attributes
      )
    end

    # @return [Boolean]
    def dripfeed? = dripfeed == true

    # @return [Boolean]
    def refill? = refill == true

    # @return [Boolean]
    def cancel? = cancel == true
  end
end
