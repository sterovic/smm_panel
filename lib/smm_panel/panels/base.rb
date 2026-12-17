# frozen_string_literal: true

module SmmPanel
  module Panels
    # The API most SMM panels share (the "v2" API): balance, services, add,
    # status, refill, refill_status and cancel. Turns each call into a
    # request and each answer into this gem's value objects.
    #
    # A panel that speaks this API needs only a subclass setting its
    # endpoint, plus overrides where it differs:
    #
    #   class MyPanel < SmmPanel::Panels::Base
    #     BASE_URL = "https://mypanel.example/api/v2"
    #   end
    #
    # Single-ID calls (#order_status, #refill_order...) are sent through the
    # bulk form of the action, which every panel supports with the same
    # answer format, so each action has one response parser.
    #
    # Use panels through {SmmPanel::Client} rather than directly.
    class Base
      # The most IDs a bulk call accepts.
      MAX_BULK_SIZE = 100

      class << self
        # @return [String] the panel's API endpoint
        def base_url
          self::BASE_URL
        end

        # @return [Boolean] whether the services action reports statistics
        #   when asked with include_stats
        def supports_service_statistics?
          false
        end
      end

      # @param connection [Connection]
      def initialize(connection)
        @connection = connection
      end

      # @return [Balance]
      def balance
        body = expect_hash(post("balance"), "balance")
        raise ResponseError, "The balance answer has no balance: #{body.inspect}" unless body.key?("balance")

        Balance.from_api(body)
      end

      # @param include_stats [Boolean] ask for statistics; ignored by panels
      #   that do not report them, whose services then have nil statistics
      # @return [Array<Service>]
      def services(include_stats: false)
        params = include_stats && self.class.supports_service_statistics? ? { include_stats: 1 } : {}
        body = post("services", params)
        raise ResponseError, "Expected a list of services, got #{body.class}" unless body.is_a?(Array)

        body.map { |attributes| Service.from_api(expect_hash(attributes, "services")) }
      end

      # @param service [Integer, String]
      # @param link [String, nil]
      # @param quantity [Integer, nil]
      # @param options [Hash] the order type's other parameters
      # @return [Integer] the new order's ID
      def add_order(service:, link: nil, quantity: nil, **options)
        params = { service: service, link: link, quantity: quantity, **options }.compact
        body = expect_hash(post("add", params.transform_values { |value| form_value(value) }), "add")
        order_id = Coercion.integer(body["order"])
        raise ResponseError, "The add answer has no order ID: #{body.inspect}" unless order_id

        order_id
      end

      # @param order_id [Integer, String]
      # @return [OrderStatus]
      def order_status(order_id)
        single(order_id) { |ids| fetch_order_statuses(ids) }
      end

      # @param order_ids [Array<Integer, String>]
      # @return [Hash{Integer => OrderStatus, Failure}]
      def order_statuses(order_ids)
        bulk(order_ids) { |ids| fetch_order_statuses(ids) }
      end

      # @param order_id [Integer, String]
      # @return [Refill]
      def refill_order(order_id)
        single(order_id) { |ids| fetch_refills(ids) }
      end

      # @param order_ids [Array<Integer, String>]
      # @return [Hash{Integer => Refill, Failure}]
      def refill_orders(order_ids)
        bulk(order_ids) { |ids| fetch_refills(ids) }
      end

      # @param refill_id [Integer, String]
      # @return [RefillStatus]
      def refill_status(refill_id)
        single(refill_id) { |ids| fetch_refill_statuses(ids) }
      end

      # @param refill_ids [Array<Integer, String>]
      # @return [Hash{Integer => RefillStatus, Failure}]
      def refill_statuses(refill_ids)
        bulk(refill_ids) { |ids| fetch_refill_statuses(ids) }
      end

      # @param order_id [Integer, String]
      # @return [Cancellation]
      def cancel_order(order_id)
        single(order_id) { |ids| fetch_cancellations(ids) }
      end

      # @param order_ids [Array<Integer, String>]
      # @return [Hash{Integer => Cancellation, Failure}]
      def cancel_orders(order_ids)
        bulk(order_ids) { |ids| fetch_cancellations(ids) }
      end

      private

      attr_reader :connection

      def post(action, params = {})
        connection.post(action, params)
      end

      # Answer: {"<order id>": {"status": "Partial", ...} or {"error": "..."}}
      def fetch_order_statuses(ids)
        body = expect_hash(post("status", orders: ids.join(",")), "status")

        body.each_with_object({}) do |(key, item), results|
          id = Coercion.integer(key)
          results[id] = build_result(id, item) { OrderStatus.from_api(id, item) } if id
        end
      end

      # Answer: [{"order": 1, "refill": 1}, {"order": 2, "refill": {"error": "..."}}]
      def fetch_refills(ids)
        items_by_id(post("refill", orders: ids.join(",")), "order", "refill").to_h do |id, item|
          [id, build_result(id, item, "refill") { refill_from(id, item) }]
        end
      end

      # Answer: [{"refill": 1, "status": "Completed"}, {"refill": 2, "status": {"error": "..."}}]
      def fetch_refill_statuses(ids)
        items_by_id(post("refill_status", refills: ids.join(",")), "refill", "refill_status").to_h do |id, item|
          status = build_result(id, item, "status") do
            RefillStatus.new(refill_id: id, status: Coercion.status(item["status"]))
          end
          [id, status]
        end
      end

      # Answer: [{"order": 1, "cancel": 1}, {"order": 2, "cancel": {"error": "..."}}]
      def fetch_cancellations(ids)
        items_by_id(post("cancel", orders: ids.join(",")), "order", "cancel").to_h do |id, item|
          [id, build_result(id, item, "cancel") { cancellation_from(id, item) }]
        end
      end

      def refill_from(id, item)
        refill_id = Coercion.integer(item["refill"])
        refill_id ? Refill.new(order_id: id, refill_id: refill_id) : unexpected(id, item)
      end

      def cancellation_from(id, item)
        cancel_id = Coercion.integer(item["cancel"])
        cancel_id ? Cancellation.new(order_id: id, cancel_id: cancel_id) : unexpected(id, item)
      end

      # A panel reports an item's error either on the item itself
      # ({"order": 1, "error": "..."}) or under the action's key
      # ({"order": 1, "refill": {"error": "..."}}).
      def build_result(id, item, nested_key = nil)
        return unexpected(id, item) unless item.is_a?(Hash)

        message = ApiError.message_in(item) || (nested_key && ApiError.message_in(item[nested_key]))
        message ? Failure.new(id: id, message: message) : yield
      end

      def unexpected(id, item)
        raise ResponseError, "Unexpected answer from the panel for #{id}: #{item.inspect}"
      end

      # Bulk answers are lists; a panel may answer a one-ID request with the
      # item alone instead of a one-item list.
      def items_by_id(body, id_key, action)
        items = body.is_a?(Hash) ? [body] : body
        unless items.is_a?(Array) && items.all?(Hash)
          raise ResponseError, "Expected a list from #{action}, got: #{body.inspect}"
        end

        items.each_with_object({}) do |item, by_id|
          id = Coercion.integer(item[id_key])
          by_id[id] = item if id
        end
      end

      def bulk(ids)
        ids = normalize_ids(ids)
        results = yield(ids)

        ids.to_h do |id|
          [id, results.fetch(id) { Failure.new(id: id, message: "The panel returned no result for #{id}") }]
        end
      end

      def single(id)
        id = normalize_id(id)
        result = yield([id]).fetch(id) { raise ResponseError, "The panel returned no result for #{id}" }
        raise ApiError, result.message if result.failure?

        result
      end

      def normalize_ids(ids)
        ids = Array(ids).map { |id| normalize_id(id) }.uniq
        raise ArgumentError, "Pass at least one ID" if ids.empty?
        raise ArgumentError, "Pass at most #{MAX_BULK_SIZE} IDs, got #{ids.size}" if ids.size > MAX_BULK_SIZE

        ids
      end

      def normalize_id(id)
        Coercion.integer(id) || raise(ArgumentError, "Invalid ID: #{id.inspect}")
      end

      # Panels expect lists (comments, usernames...) one per line, and dates
      # as day/month/year.
      def form_value(value)
        case value
        when Array then value.join("\n")
        when Date then value.strftime("%d/%m/%Y")
        else value
        end
      end

      def expect_hash(body, action)
        return body if body.is_a?(Hash)

        raise ResponseError, "Expected a JSON object from #{action}, got: #{body.inspect}"
      end
    end
  end
end
