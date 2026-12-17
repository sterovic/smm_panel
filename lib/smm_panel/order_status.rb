# frozen_string_literal: true

module SmmPanel
  # Where an order stands.
  #
  # @!attribute [r] order_id
  #   @return [Integer]
  # @!attribute [r] status
  #   @return [Symbol, nil] the panel's status label as a symbol: :pending,
  #     :in_progress, :processing, :completed, :partial or :canceled. A label
  #     this gem does not know is converted the same way ("On hold" becomes
  #     :on_hold); the original text is in raw["status"].
  # @!attribute [r] charge
  #   @return [BigDecimal, nil] what the order cost
  # @!attribute [r] start_count
  #   @return [Integer, nil] the count (followers, views...) when delivery started
  # @!attribute [r] remains
  #   @return [Integer, nil] units not delivered (yet)
  # @!attribute [r] currency
  #   @return [String, nil]
  # @!attribute [r] raw
  #   @return [Hash] the status exactly as the panel sent it
  class OrderStatus < Data.define(:order_id, :status, :charge, :start_count, :remains, :currency, :raw)
    include Success

    # @api private
    def self.from_api(order_id, attributes)
      new(
        order_id: order_id,
        status: Coercion.status(attributes["status"]),
        charge: Coercion.decimal(attributes["charge"]),
        start_count: Coercion.integer(attributes["start_count"]),
        remains: Coercion.integer(attributes["remains"]),
        currency: attributes["currency"],
        raw: attributes
      )
    end

    # @return [Boolean]
    def pending? = status == :pending

    # @return [Boolean]
    def in_progress? = status == :in_progress

    # @return [Boolean]
    def processing? = status == :processing

    # @return [Boolean]
    def completed? = status == :completed

    # @return [Boolean] whether the order stopped before delivering everything;
    #   the undelivered part (#remains) is refunded
    def partial? = status == :partial

    # @return [Boolean]
    def canceled? = status == :canceled

    # @return [Boolean] whether the order has reached a final status and will
    #   not change any more
    def finished? = completed? || partial? || canceled?
  end
end
