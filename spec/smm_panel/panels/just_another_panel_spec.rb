# frozen_string_literal: true

RSpec.describe SmmPanel::Panels::JustAnotherPanel do
  let(:url) { described_class.base_url }

  it_behaves_like "a standard SMM panel", panel: :jap, url: "https://justanotherpanel.com/api/v2"

  describe "services with statistics" do
    subject(:client) { SmmPanel::Client.new(panel: :jap, api_key: PanelRequestHelpers::API_KEY) }

    it "is not supported" do
      expect(client.supports_service_statistics?).to be(false)
    end

    it "ignores include_stats, so the same call works on every panel" do
      stub_panel(url, action: "services", fixture: "jap/services")

      expect(client.services(include_stats: true).map(&:statistics)).to all(be_nil)
    end
  end

  it "leaves out the fields JAP does not send" do
    stub_panel(url, action: "services", fixture: "jap/services")
    client = SmmPanel::Client.new(panel: :jap, api_key: PanelRequestHelpers::API_KEY)

    expect(client.services.first).to have_attributes(description: nil, dripfeed: nil, dripfeed?: false)
  end
end
