# frozen_string_literal: true

module SmmPanel
  # Turns the loosely typed values panels answer with into Ruby types.
  # Panels are inconsistent: YTbot sends "280" where JAP sends 280, and
  # money always arrives as a string such as "0.27819".
  #
  # Every method returns nil for a missing or unreadable value rather than
  # guessing.
  #
  # @api private
  module Coercion
    TRUE_VALUES = [true, 1, "1", "true", "yes"].freeze
    FALSE_VALUES = [false, 0, "0", "false", "no"].freeze

    module_function

    # @return [BigDecimal, nil]
    def decimal(value)
      case value
      when BigDecimal then value
      when Integer, String then BigDecimal(value.to_s.strip, exception: false)
      when Float then BigDecimal(value.to_s)
      end
    end

    # @return [Integer, nil]
    def integer(value)
      case value
      when Integer then value
      when Float then value.to_i if value.finite? && value == value.floor
      when String then Integer(value.strip, 10, exception: false)
      end
    end

    # @return [Float, nil]
    def float(value)
      case value
      when Numeric then value.to_f
      when String then Float(value.strip, exception: false)
      end
    end

    # @return [Boolean, nil]
    def boolean(value)
      value = value.strip.downcase if value.is_a?(String)
      return true if TRUE_VALUES.include?(value)

      false if FALSE_VALUES.include?(value)
    end

    # Turns a status label into a symbol: "In progress" becomes :in_progress.
    # Both spellings of "Canceled"/"Cancelled" become :canceled.
    #
    # @return [Symbol, nil]
    def status(value)
      return if value.nil?

      key = value.to_s.strip.downcase.gsub(/[^a-z0-9]+/, "_").delete_prefix("_").delete_suffix("_")
      return if key.empty?

      key == "cancelled" ? :canceled : key.to_sym
    end
  end
end
