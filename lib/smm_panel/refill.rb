# frozen_string_literal: true

module SmmPanel
  # A refill request the panel accepted.
  #
  # @!attribute [r] order_id
  #   @return [Integer] the order being refilled
  # @!attribute [r] refill_id
  #   @return [Integer] the ID of the refill request, for {Client#refill_status}
  class Refill < Data.define(:order_id, :refill_id)
    include Success
  end

  # Where a refill request stands.
  #
  # @!attribute [r] refill_id
  #   @return [Integer]
  # @!attribute [r] status
  #   @return [Symbol, nil] the panel's status label as a symbol, such as
  #     :pending, :awaiting, :in_progress, :completed or :rejected
  class RefillStatus < Data.define(:refill_id, :status)
    include Success

    # @return [Boolean]
    def completed? = status == :completed

    # @return [Boolean]
    def rejected? = status == :rejected
  end
end
