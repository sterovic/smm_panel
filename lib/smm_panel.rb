# frozen_string_literal: true

require "bigdecimal"
require "date"
require "json"
require "net/http"
require "openssl"
require "uri"

require_relative "smm_panel/version"
require_relative "smm_panel/errors"
require_relative "smm_panel/coercion"
require_relative "smm_panel/results"
require_relative "smm_panel/balance"
require_relative "smm_panel/service_statistics"
require_relative "smm_panel/service"
require_relative "smm_panel/order_status"
require_relative "smm_panel/refill"
require_relative "smm_panel/cancellation"
require_relative "smm_panel/connection"
require_relative "smm_panel/panels/base"
require_relative "smm_panel/panels/ytbot"
require_relative "smm_panel/panels/just_another_panel"
require_relative "smm_panel/panels"
require_relative "smm_panel/configuration"
require_relative "smm_panel/client"

# A Ruby client for SMM panel reseller APIs: YTbot, JustAnotherPanel, and any
# panel using the same standard API.
#
# @example
#   SmmPanel.configure do |config|
#     config.panel = :ytbot
#     config.api_key = ENV.fetch("YTBOT_API_KEY")
#   end
#
#   SmmPanel.client.balance
#   SmmPanel.client(panel: :jap, api_key: ENV.fetch("JAP_API_KEY")).services
module SmmPanel
  class << self
    # @return [Configuration] the application-wide defaults
    def configuration
      @configuration ||= Configuration.new
    end

    # Sets the application-wide defaults, typically once at boot.
    #
    # @yieldparam config [Configuration]
    # @return [Configuration]
    def configure
      yield configuration
      configuration
    end

    # Restores the default configuration. Meant for tests.
    #
    # @return [Configuration]
    def reset_configuration!
      @configuration = Configuration.new
    end

    # Builds a {Client}; a shorthand for {Client#initialize Client.new}.
    #
    # @param options [Hash] see {Client#initialize}
    # @return [Client]
    def client(**options)
      Client.new(**options)
    end
  end
end
