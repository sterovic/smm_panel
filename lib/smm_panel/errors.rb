# frozen_string_literal: true

module SmmPanel
  # Base class of every error this gem raises. Rescue it to handle any failure
  # coming from SmmPanel.
  class Error < StandardError; end

  # The gem is misconfigured: no panel selected, an unknown panel name, or no
  # API key for the selected panel. Raised before any request is made.
  class ConfigurationError < Error; end

  # The panel could not be reached (DNS failure, refused connection, TLS
  # failure, connect timeout). The request was never delivered, so it is
  # always safe to retry.
  class ConnectionError < Error; end

  # The request was delivered, but the answer was unusable: a server error,
  # a body that is not JSON, or JSON of an unexpected shape.
  #
  # Whether the panel acted on the request is unknown. Before retrying a
  # request that spends money ({Client#add_order}), check whether the order
  # was placed.
  class ResponseError < Error
    # @return [Integer, nil] the HTTP status code, when there was a response
    attr_reader :http_status

    # @param message [String]
    # @param http_status [Integer, nil]
    def initialize(message = nil, http_status: nil)
      super(message)
      @http_status = http_status
    end
  end

  # The request was sent, but no answer arrived within the read timeout.
  # Carries the same caveat as {ResponseError}: the panel may still have
  # acted on it.
  class TimeoutError < ResponseError; end

  # The panel answered and refused the request: invalid API key, not enough
  # funds, incorrect order ID, an unknown service, and so on. The message is
  # the panel's own text, which differs from one panel to another.
  #
  # Retrying the same request usually gives the same answer.
  class ApiError < Error
    # Keys under which panels put their error message. Most use "error",
    # some use "error_msg" and "error_type".
    ERROR_KEYS = %w[error error_msg error_type].freeze

    # @return [Object, nil] the parsed JSON body the panel answered with
    attr_reader :response

    # @return [Integer, nil] the HTTP status code of the response
    attr_reader :http_status

    # @param message [String]
    # @param response [Object, nil]
    # @param http_status [Integer, nil]
    def initialize(message = nil, response: nil, http_status: nil)
      super(message)
      @response = response
      @http_status = http_status
    end

    # The error message a panel put in a JSON object, if there is one.
    #
    # @api private
    # @param value [Object] any parsed JSON value
    # @return [String, nil]
    def self.message_in(value)
      return unless value.is_a?(Hash)

      message = value.values_at(*ERROR_KEYS).find { |candidate| candidate && candidate != "" && candidate != false }
      message&.to_s
    end
  end
end
