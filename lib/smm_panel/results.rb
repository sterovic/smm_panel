# frozen_string_literal: true

module SmmPanel
  # Mixed into every value a bulk call can return per ID, so a result can be
  # checked with #success? / #failure? without inspecting its class.
  module Success
    # @return [true]
    def success? = true

    # @return [false]
    def failure? = false
  end

  # The result for one ID of a bulk call that the panel refused, while the
  # other IDs of the same call may have succeeded.
  #
  # @example
  #   client.cancel_orders([1, 2]).each_value do |result|
  #     puts result.message if result.failure?
  #   end
  #
  # @!attribute [r] id
  #   @return [Integer] the order or refill ID the failure is about
  # @!attribute [r] message
  #   @return [String] the panel's explanation, e.g. "Incorrect order ID"
  class Failure < Data.define(:id, :message)
    # @return [false]
    def success? = false

    # @return [true]
    def failure? = true
  end
end
