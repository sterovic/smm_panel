# frozen_string_literal: true

module SmmPanel
  module Panels
    # YTbot. API manual: https://www.ytbot.com/api_manual_v2
    #
    # Speaks the standard API, and also reports per-service statistics when
    # services are requested with include_stats.
    class Ytbot < Base
      # The API endpoint.
      BASE_URL = "https://www.ytbot.com/api/v2"

      # @return [true]
      def self.supports_service_statistics?
        true
      end
    end
  end
end
