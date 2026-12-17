# frozen_string_literal: true

RSpec.describe SmmPanel do
  it "has a semantic version number" do
    expect(SmmPanel::VERSION).to match(/\A\d+\.\d+\.\d+/)
  end

  describe ".configure" do
    it "sets the defaults clients are built with" do
      described_class.configure do |config|
        config.panel = :jap
        config.api_key = "key"
      end

      expect(described_class.client.panel).to eq(:jap)
    end
  end

  describe ".client" do
    it "accepts the same options as Client.new" do
      expect(described_class.client(panel: :ytbot, api_key: "key")).to be_a(SmmPanel::Client)
    end
  end
end
