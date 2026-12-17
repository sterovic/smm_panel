# frozen_string_literal: true

module SmmPanel
  # How a service has been performing. Only YTbot reports it, when services
  # are requested with include_stats: true.
  #
  # @!attribute [r] available
  #   @return [Boolean, nil] whether the service currently accepts orders
  # @!attribute [r] performance
  #   @return [Integer, nil] the panel's overall score for the service
  # @!attribute [r] advanced_drop_tracking
  #   @return [Boolean, nil]
  # @!attribute [r] uptime
  #   @return [Float, nil] a percentage
  # @!attribute [r] day
  #   @return [ServiceStatistics::Period, nil] the last 24 hours
  # @!attribute [r] week
  #   @return [ServiceStatistics::Period, nil] the last 7 days
  # @!attribute [r] month
  #   @return [ServiceStatistics::Period, nil] the last 30 days
  class ServiceStatistics < Data.define(
    :available, :performance, :advanced_drop_tracking, :uptime, :day, :week, :month
  )
    # @api private
    def self.from_api(attributes)
      new(
        available: Coercion.boolean(attributes["available"]),
        performance: Coercion.integer(attributes["performance"]),
        advanced_drop_tracking: Coercion.boolean(attributes["advanced_drop_tracking"]),
        uptime: Coercion.float(attributes["uptime"]),
        day: Period.from_api(attributes["day"]),
        week: Period.from_api(attributes["week"]),
        month: Period.from_api(attributes["month"])
      )
    end

    # @return [Boolean]
    def available? = available == true

    # Statistics of a service over one period.
    #
    # @!attribute [r] completed_orders
    #   @return [Integer, String, nil] a count, or one of the labels the panel
    #     shows instead of small or large counts, such as "Less Than 5" or
    #     "More Than 100"
    # @!attribute [r] estimated_start
    #   @return [Integer, nil] seconds until an order typically starts
    # @!attribute [r] speed_ranges
    #   @return [Array<SpeedRange>, nil]
    # @!attribute [r] eta_percent
    #   @return [Float, nil]
    # @!attribute [r] drop_rate
    #   @return [Float, nil] a percentage; 0.0 is a measured 0%, nil is no data
    class Period < Data.define(:completed_orders, :estimated_start, :speed_ranges, :eta_percent, :drop_rate)
      # @api private
      def self.from_api(attributes)
        return unless attributes.is_a?(Hash)

        completed_orders = attributes["completed_orders"]
        speed_ranges = attributes["speed_ranges"]

        new(
          completed_orders: Coercion.integer(completed_orders) || completed_orders,
          estimated_start: Coercion.integer(attributes["estimated_start"]),
          speed_ranges: speed_ranges.is_a?(Array) ? speed_ranges.map { SpeedRange.from_api(_1) } : nil,
          eta_percent: Coercion.float(attributes["eta_percent"]),
          drop_rate: Coercion.float(attributes["drop_rate"])
        )
      end
    end

    # The delivery speed of a service for orders of a given size.
    #
    # @!attribute [r] quantity_min
    #   @return [Integer, nil]
    # @!attribute [r] quantity_max
    #   @return [Integer, nil]
    # @!attribute [r] speed_per_day
    #   @return [Integer, nil] units delivered per day for orders in this range
    class SpeedRange < Data.define(:quantity_min, :quantity_max, :speed_per_day)
      # @api private
      def self.from_api(attributes)
        new(
          quantity_min: Coercion.integer(attributes["quantity_min"]),
          quantity_max: Coercion.integer(attributes["quantity_max"]),
          speed_per_day: Coercion.integer(attributes["speed_per_day"])
        )
      end
    end
  end
end
