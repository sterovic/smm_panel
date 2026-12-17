# frozen_string_literal: true

module SmmPanel
  # Application-wide defaults for {Client}, set once at boot with
  # {SmmPanel.configure}. Anything set here can be overridden per client.
  #
  # @example A Rails initializer (config/initializers/smm_panel.rb)
  #   SmmPanel.configure do |config|
  #     config.panel = :ytbot
  #     config.api_key = ENV.fetch("YTBOT_API_KEY")
  #
  #     # Keys for other panels, used when a client selects them:
  #     config.api_keys[:jap] = ENV.fetch("JAP_API_KEY")
  #   end
  class Configuration
    # Seconds to wait for a connection, unless configured.
    DEFAULT_OPEN_TIMEOUT = 5
    # Seconds to wait for an answer, unless configured. Generous because the
    # services list of a large panel can take a while.
    DEFAULT_READ_TIMEOUT = 30

    # @return [Symbol, nil] the panel a {Client} uses when none is given
    attr_reader :panel

    # @return [String, nil] the API key for {#panel}
    attr_accessor :api_key

    # @return [Hash{Symbol => String}] API keys by panel name. A key here wins
    #   over {#api_key}.
    attr_reader :api_keys

    # @return [Numeric] seconds to wait for a connection to the panel
    attr_accessor :open_timeout

    # @return [Numeric] seconds to wait for the panel's answer
    attr_accessor :read_timeout

    def initialize
      @panel = nil
      @api_key = nil
      @api_keys = {}
      @open_timeout = DEFAULT_OPEN_TIMEOUT
      @read_timeout = DEFAULT_READ_TIMEOUT
    end

    # @param name [Symbol, String, nil]
    def panel=(name)
      @panel = name&.to_sym
    end

    # @param keys [Hash{Symbol, String => String}]
    def api_keys=(keys)
      @api_keys = keys.to_h.transform_keys(&:to_sym)
    end

    # The API key to use for a panel. {#api_key} belongs to {#panel} only,
    # so another panel never gets sent the wrong panel's key.
    #
    # @param name [Symbol, String]
    # @return [String, nil]
    def api_key_for(name)
      name = name.to_sym
      api_keys.transform_keys(&:to_sym)[name] || (api_key if name == panel)
    end

    # Never shows API keys.
    def inspect
      "#<#{self.class.name} panel=#{panel.inspect} api_key=#{api_key ? "[FILTERED]" : "nil"} " \
        "api_keys=#{api_keys.keys.inspect} open_timeout=#{open_timeout} read_timeout=#{read_timeout}>"
    end
  end
end
