# frozen_string_literal: true

RSpec.describe SmmPanel::Client do
  let(:ytbot_url) { "https://www.ytbot.com/api/v2" }
  let(:jap_url) { "https://justanotherpanel.com/api/v2" }

  describe "choosing the panel and API key" do
    it "uses the configured panel and key by default" do
      SmmPanel.configure do |config|
        config.panel = :ytbot
        config.api_key = "ytbot-key"
      end
      stub_request(:post, ytbot_url).with(body: { key: "ytbot-key", action: "balance" })
                                    .to_return(body: '{"balance": "1", "currency": "USD"}')

      expect(described_class.new.balance.amount).to eq(1)
    end

    it "lets each client pick another panel and key" do
      SmmPanel.configure do |config|
        config.panel = :ytbot
        config.api_key = "ytbot-key"
      end
      stub_request(:post, jap_url).with(body: { key: "jap-key", action: "balance" })
                                  .to_return(body: '{"balance": "2", "currency": "USD"}')

      expect(described_class.new(panel: :jap, api_key: "jap-key").balance.amount).to eq(2)
    end

    it "uses the key configured for the panel it picks" do
      SmmPanel.configure do |config|
        config.panel = :ytbot
        config.api_key = "ytbot-key"
        config.api_keys[:jap] = "jap-key"
      end
      stub_request(:post, jap_url).with(body: { key: "jap-key", action: "balance" })
                                  .to_return(body: '{"balance": "3", "currency": "USD"}')

      expect(described_class.new(panel: "jap").balance.amount).to eq(3)
    end

    it "never sends one panel's key to another panel" do
      SmmPanel.configure do |config|
        config.panel = :ytbot
        config.api_key = "ytbot-key"
      end

      expect { described_class.new(panel: :jap) }.to raise_error(SmmPanel::ConfigurationError, /No API key for :jap/)
    end

    it "requires a panel" do
      expect { described_class.new(api_key: "key") }.to raise_error(SmmPanel::ConfigurationError, /No panel selected/)
    end

    it "rejects an unknown panel, listing the known ones" do
      expect { described_class.new(panel: :other, api_key: "key") }
        .to raise_error(SmmPanel::ConfigurationError, "Unknown panel :other. Available panels: :ytbot, :jap")
    end

    it "rejects a blank API key" do
      expect { described_class.new(panel: :ytbot, api_key: " ") }.to raise_error(SmmPanel::ConfigurationError)
    end
  end

  it "reports its panel" do
    expect(described_class.new(panel: "jap", api_key: "key").panel).to eq(:jap)
  end

  it "never shows the API key when inspected" do
    expect(described_class.new(panel: :ytbot, api_key: "secret-key").inspect).to eq("#<SmmPanel::Client panel=:ytbot>")
  end
end
