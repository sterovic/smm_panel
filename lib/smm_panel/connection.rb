# frozen_string_literal: true

module SmmPanel
  # Speaks the HTTP side of the SMM panel API: every call is a form-encoded
  # POST of the API key, an action and the action's parameters to one
  # endpoint, answered with JSON.
  #
  # It turns transport failures and error answers into this gem's errors and
  # returns the parsed JSON otherwise. It never retries: Net::HTTP does not
  # retry POST requests, and neither does this class, because a repeated
  # "add" could place an order twice.
  #
  # @api private
  class Connection
    USER_AGENT = "smm_panel/#{VERSION} (Ruby #{RUBY_VERSION})".freeze

    # The request never reached the panel.
    NOT_DELIVERED_ERRORS = [
      Net::OpenTimeout, SocketError, Errno::ECONNREFUSED, Errno::EHOSTUNREACH,
      Errno::ENETUNREACH, OpenSSL::SSL::SSLError
    ].freeze

    # The request may have reached the panel, but no answer came back.
    NO_ANSWER_ERRORS = [Errno::ECONNRESET, Errno::EPIPE, EOFError].freeze
    TIMEOUT_ERRORS = [Net::ReadTimeout, Net::WriteTimeout].freeze

    # @return [URI::HTTPS]
    attr_reader :uri

    # @param base_url [String] the panel's API endpoint
    # @param api_key [String]
    # @param open_timeout [Numeric] seconds to wait for the connection
    # @param read_timeout [Numeric] seconds to wait for the answer
    def initialize(base_url:, api_key:, open_timeout:, read_timeout:)
      @uri = URI(base_url)
      @api_key = api_key
      @open_timeout = open_timeout
      @read_timeout = read_timeout
    end

    # @param action [String] the API action, e.g. "balance"
    # @param params [Hash] the action's parameters
    # @return [Hash, Array] the parsed JSON answer
    # @raise [ConnectionError, TimeoutError, ResponseError, ApiError]
    def post(action, params = {})
      parse(deliver(action, params), action)
    end

    # Never shows the API key.
    def inspect
      "#<#{self.class.name} #{uri}>"
    end

    private

    def deliver(action, params)
      request = build_request(action, params)
      Net::HTTP.start(uri.host, uri.port, **http_options) { |http| http.request(request) }
    rescue *NOT_DELIVERED_ERRORS => e
      raise ConnectionError, "Could not connect to #{uri.host} (#{e.class}: #{e.message})"
    rescue *TIMEOUT_ERRORS => e
      raise TimeoutError, "#{uri.host} did not answer the #{action} request in time (#{e.class})"
    rescue *NO_ANSWER_ERRORS => e
      raise ResponseError, "#{uri.host} dropped the connection during the #{action} request (#{e.class})"
    end

    def build_request(action, params)
      request = Net::HTTP::Post.new(uri.request_uri, "Accept" => "application/json", "User-Agent" => USER_AGENT)
      request.set_form_data(params.merge(key: @api_key, action: action))
      request
    end

    def http_options
      { use_ssl: uri.scheme == "https", open_timeout: @open_timeout, read_timeout: @read_timeout,
        write_timeout: @read_timeout }
    end

    def parse(response, action)
      http_status = response.code.to_i
      body = parse_json(response.body, action, http_status)

      if (message = ApiError.message_in(body))
        raise ApiError.new(message, response: body, http_status: http_status)
      end
      unless response.is_a?(Net::HTTPSuccess)
        raise ResponseError.new("#{uri.host} answered #{action} with HTTP #{http_status}", http_status: http_status)
      end

      body
    end

    def parse_json(body, action, http_status)
      JSON.parse(body.to_s)
    rescue JSON::ParserError
      raise ResponseError.new("#{uri.host} answered #{action} with a body that is not JSON (HTTP #{http_status})",
                              http_status: http_status)
    end
  end
end
