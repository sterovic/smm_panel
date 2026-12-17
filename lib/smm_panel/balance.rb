# frozen_string_literal: true

module SmmPanel
  # The panel account's balance.
  #
  # @!attribute [r] amount
  #   @return [BigDecimal] the funds left on the panel account
  # @!attribute [r] currency
  #   @return [String] an ISO currency code such as "USD"
  class Balance < Data.define(:amount, :currency)
    # @api private
    def self.from_api(attributes)
      new(amount: Coercion.decimal(attributes["balance"]), currency: attributes["currency"])
    end
  end
end
