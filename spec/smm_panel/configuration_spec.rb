# frozen_string_literal: true

RSpec.describe SmmPanel::Configuration do
  subject(:config) { described_class.new }

  it "has sensible timeouts by default" do
    expect(config).to have_attributes(open_timeout: 5, read_timeout: 30)
  end

  describe "#api_key_for" do
    before do
      config.panel = "ytbot"
      config.api_key = "ytbot-key"
    end

    it "gives the API key to the configured panel" do
      expect(config.api_key_for(:ytbot)).to eq("ytbot-key")
    end

    it "does not give it to any other panel" do
      expect(config.api_key_for(:jap)).to be_nil
    end

    it "prefers a key set for the panel itself" do
      config.api_keys = { "ytbot" => "other-key", "jap" => "jap-key" }

      expect([config.api_key_for(:ytbot), config.api_key_for("jap")]).to eq(%w[other-key jap-key])
    end
  end

  it "never shows API keys when inspected" do
    config.api_key = "secret-1"
    config.api_keys[:jap] = "secret-2"

    expect(config.inspect).not_to include("secret")
  end
end
