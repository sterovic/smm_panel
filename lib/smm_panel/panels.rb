# frozen_string_literal: true

module SmmPanel
  # The registry of panels a {Client} can talk to, by name.
  #
  # Built in: :ytbot and :jap. Any other panel speaking the standard SMM
  # panel API can be added at boot:
  #
  #   class MyPanel < SmmPanel::Panels::Base
  #     BASE_URL = "https://mypanel.example/api/v2"
  #   end
  #
  #   SmmPanel::Panels.register(:my_panel, MyPanel)
  #   SmmPanel::Client.new(panel: :my_panel, api_key: "...")
  module Panels
    @registry = {}

    class << self
      # @param name [Symbol, String]
      # @param panel_class [Class<Panels::Base>]
      # @return [void]
      def register(name, panel_class)
        unless panel_class.is_a?(Class) && panel_class <= Base
          raise ArgumentError, "#{panel_class.inspect} is not a subclass of SmmPanel::Panels::Base"
        end

        @registry[name.to_sym] = panel_class
      end

      # @param name [Symbol, String]
      # @return [Class<Panels::Base>]
      # @raise [ConfigurationError] when no panel has that name
      def fetch(name)
        @registry.fetch(name.to_sym) do
          available = names.map(&:inspect).join(", ")
          raise ConfigurationError, "Unknown panel #{name.inspect}. Available panels: #{available}"
        end
      end

      # @return [Array<Symbol>] the names of all registered panels
      def names
        @registry.keys
      end
    end

    register :ytbot, Ytbot
    register :jap, JustAnotherPanel
  end
end
