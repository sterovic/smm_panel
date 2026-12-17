# frozen_string_literal: true

module SmmPanel
  # A cancellation request the panel accepted. An accepted request does not
  # mean the order is canceled or refunded yet: check {Client#order_status}
  # until it reports :canceled (or :partial).
  #
  # @!attribute [r] order_id
  #   @return [Integer] the order to cancel
  # @!attribute [r] cancel_id
  #   @return [Integer] the ID of the cancellation request
  class Cancellation < Data.define(:order_id, :cancel_id)
    include Success
  end
end
