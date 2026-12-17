# frozen_string_literal: true

RSpec.describe SmmPanel::Panels::Ytbot do
  let(:url) { described_class.base_url }

  it_behaves_like "a standard SMM panel", panel: :ytbot, url: "https://www.ytbot.com/api/v2"

  describe "services with statistics" do
    subject(:client) { SmmPanel::Client.new(panel: :ytbot, api_key: PanelRequestHelpers::API_KEY) }

    before do
      stub_panel(url, action: "services", params: { include_stats: 1 }, fixture: "ytbot/services_with_stats")
    end

    it "is supported" do
      expect(client.supports_service_statistics?).to be(true)
    end

    it "asks for and returns each service's statistics" do
      statistics = client.services(include_stats: true).first.statistics

      expect(statistics).to have_attributes(available?: true, performance: 87, advanced_drop_tracking: false,
                                            uptime: 99.5)
    end

    it "returns the statistics of each period" do
      statistics = client.services(include_stats: true).first.statistics

      expect(statistics.week).to have_attributes(completed_orders: 42, estimated_start: 1800, eta_percent: 93.2,
                                                 drop_rate: 0.0)
      expect(statistics.week.speed_ranges.first).to eq(
        SmmPanel::ServiceStatistics::SpeedRange.new(quantity_min: 50, quantity_max: 1000, speed_per_day: 5000)
      )
    end

    it "keeps the labels the panel shows instead of small or large order counts" do
      statistics = client.services(include_stats: true).first.statistics

      expect(statistics.day).to have_attributes(completed_orders: "Less Than 5", drop_rate: nil, speed_ranges: nil)
      expect(statistics.month.completed_orders).to eq("More Than 100")
    end
  end

  describe "services without statistics" do
    it "does not ask for them" do
      stub_panel(url, action: "services", fixture: "ytbot/services")
      client = SmmPanel::Client.new(panel: :ytbot, api_key: PanelRequestHelpers::API_KEY)

      expect(client.services.map(&:statistics)).to all(be_nil)
    end
  end
end
