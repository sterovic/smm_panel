# frozen_string_literal: true

module SmmPanel
  # The entry point for talking to a panel. A client is bound to one panel
  # and one API key; build another client to talk to another panel.
  #
  # Clients hold no mutable state and open a new HTTP connection per call,
  # so a client can be shared between threads.
  #
  # @example Using the configured defaults
  #   client = SmmPanel::Client.new
  #   client.balance # => #<data SmmPanel::Balance amount=0.10084292e3, currency="USD">
  #
  # @example Choosing the panel per client
  #   jap = SmmPanel::Client.new(panel: :jap, api_key: ENV.fetch("JAP_API_KEY"))
  #   jap.services.first.name
  class Client
    # @return [Symbol] the panel this client talks to
    attr_reader :panel

    # @param panel [Symbol, String, nil] a registered panel name (:ytbot,
    #   :jap); defaults to {Configuration#panel}
    # @param api_key [String, nil] defaults to the configured key for the panel
    #   ({Configuration#api_key_for})
    # @param open_timeout [Numeric, nil] defaults to {Configuration#open_timeout}
    # @param read_timeout [Numeric, nil] defaults to {Configuration#read_timeout}
    # @param configuration [Configuration] where defaults come from
    # @raise [ConfigurationError] when no panel is selected, the panel is
    #   unknown, or there is no API key for it
    def initialize(panel: nil, api_key: nil, open_timeout: nil, read_timeout: nil,
                   configuration: SmmPanel.configuration)
      @panel = (panel || configuration.panel)&.to_sym
      raise ConfigurationError, "No panel selected. Pass panel: or set SmmPanel.configuration.panel" unless @panel

      panel_class = Panels.fetch(@panel)
      connection = Connection.new(
        base_url: panel_class.base_url,
        api_key: resolve_api_key(api_key, configuration),
        open_timeout: open_timeout || configuration.open_timeout,
        read_timeout: read_timeout || configuration.read_timeout
      )
      @adapter = panel_class.new(connection)
    end

    # @return [Boolean] whether {#services} can include statistics for this
    #   panel
    def supports_service_statistics?
      @adapter.class.supports_service_statistics?
    end

    # The account's balance.
    #
    # @return [Balance]
    # @raise [Error] see the error classes for which to retry
    #
    # @example
    #   balance = client.balance
    #   balance.amount   # => 0.10084292e3 (BigDecimal)
    #   balance.currency # => "USD"
    def balance
      @adapter.balance
    end

    # Every service the panel sells.
    #
    # @param include_stats [Boolean] also fetch each service's
    #   {ServiceStatistics}. Only YTbot reports them; for other panels the
    #   option is ignored and {Service#statistics} is nil (see
    #   {#supports_service_statistics?}).
    # @return [Array<Service>]
    # @raise [Error]
    #
    # @example
    #   client.services(include_stats: true).select { _1.statistics&.available? }
    def services(include_stats: false)
      @adapter.services(include_stats: include_stats)
    end

    # Places an order and returns its ID. The parameters beyond service, link
    # and quantity depend on the service's {Service#type}; see the README for
    # each order type. Arrays (comments, usernames...) are sent one item per
    # line and Dates as day/month/year.
    #
    # This spends money and is never retried. After a {ResponseError}
    # (including {TimeoutError}) the order may or may not have been placed.
    #
    # @param service [Integer, String] the service ID ({Service#id})
    # @param link [String, nil] the page to deliver to; omitted by a few order
    #   types (Subscriptions)
    # @param quantity [Integer, nil] omitted by order types with a fixed or
    #   derived quantity (Package, Custom Comments)
    # @param options [Hash] the order type's other parameters, e.g. runs:,
    #   interval:, comments:, usernames:, answer_number:
    # @return [Integer] the new order's ID
    # @raise [Error]
    #
    # @example A default order
    #   client.add_order(service: 1, link: "https://instagram.com/p/abc", quantity: 1000)
    #   # => 23501
    #
    # @example Custom comments
    #   client.add_order(service: 7, link: "https://instagram.com/p/abc", comments: ["Nice!", "Love it"])
    def add_order(service:, link: nil, quantity: nil, **options)
      @adapter.add_order(service: service, link: link, quantity: quantity, **options)
    end

    # @param order_id [Integer, String]
    # @return [OrderStatus]
    # @raise [ApiError] when the panel does not know the order
    # @raise [Error]
    #
    # @example
    #   status = client.order_status(23501)
    #   status.status     # => :partial
    #   status.remains    # => 157
    #   status.finished?  # => true
    def order_status(order_id)
      @adapter.order_status(order_id)
    end

    # The statuses of up to 100 orders in one request.
    #
    # @param order_ids [Array<Integer, String>]
    # @return [Hash{Integer => OrderStatus, Failure}] keyed by every
    #   requested ID; a {Failure} for each order the panel refused
    # @raise [ArgumentError] for no IDs or more than 100
    # @raise [Error] when the request as a whole fails
    #
    # @example
    #   client.order_statuses([1, 10]).each do |order_id, result|
    #     result.success? ? puts(result.status) : warn(result.message)
    #   end
    def order_statuses(order_ids)
      @adapter.order_statuses(order_ids)
    end

    # Asks the panel to refill an order whose count dropped.
    #
    # @param order_id [Integer, String]
    # @return [Refill]
    # @raise [ApiError] when the panel refuses, e.g. "Refill days are over"
    # @raise [Error]
    def refill_order(order_id)
      @adapter.refill_order(order_id)
    end

    # Refills up to 100 orders in one request.
    #
    # @param order_ids [Array<Integer, String>]
    # @return [Hash{Integer => Refill, Failure}]
    # @raise [ArgumentError] for no IDs or more than 100
    # @raise [Error] when the request as a whole fails
    def refill_orders(order_ids)
      @adapter.refill_orders(order_ids)
    end

    # @param refill_id [Integer, String] a {Refill#refill_id}
    # @return [RefillStatus]
    # @raise [ApiError] when the panel does not know the refill
    # @raise [Error]
    def refill_status(refill_id)
      @adapter.refill_status(refill_id)
    end

    # The statuses of up to 100 refills in one request.
    #
    # @param refill_ids [Array<Integer, String>]
    # @return [Hash{Integer => RefillStatus, Failure}]
    # @raise [ArgumentError] for no IDs or more than 100
    # @raise [Error] when the request as a whole fails
    def refill_statuses(refill_ids)
      @adapter.refill_statuses(refill_ids)
    end

    # Asks the panel to cancel an order. Acceptance is not cancellation:
    # poll {#order_status} until it reports :canceled or :partial.
    #
    # @param order_id [Integer, String]
    # @return [Cancellation]
    # @raise [ApiError] when the panel refuses
    # @raise [Error]
    def cancel_order(order_id)
      @adapter.cancel_order(order_id)
    end

    # Asks the panel to cancel up to 100 orders in one request.
    #
    # @param order_ids [Array<Integer, String>]
    # @return [Hash{Integer => Cancellation, Failure}]
    # @raise [ArgumentError] for no IDs or more than 100
    # @raise [Error] when the request as a whole fails
    def cancel_orders(order_ids)
      @adapter.cancel_orders(order_ids)
    end

    # Never shows the API key.
    def inspect
      "#<#{self.class.name} panel=#{panel.inspect}>"
    end

    private

    def resolve_api_key(api_key, configuration)
      api_key = (api_key || configuration.api_key_for(panel)).to_s.strip
      return api_key unless api_key.empty?

      raise ConfigurationError, "No API key for #{panel.inspect}. Pass api_key: or set it in SmmPanel.configure"
    end
  end
end
