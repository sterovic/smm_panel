# frozen_string_literal: true

module SmmPanel
  module Panels
    # JustAnotherPanel (JAP). API documentation: https://justanotherpanel.com/api
    #
    # Speaks the standard API. Does not report service statistics.
    class JustAnotherPanel < Base
      # The API endpoint.
      BASE_URL = "https://justanotherpanel.com/api/v2"
    end
  end
end
