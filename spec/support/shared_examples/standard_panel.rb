# frozen_string_literal: true

# The behavior every panel speaking the standard API must have. Each panel's
# fixtures hold the same data in that panel's own format (YTbot quotes IDs,
# JAP does not; they report errors in different places).
RSpec.shared_examples "a standard SMM panel" do |panel:, url:|
  subject(:client) { SmmPanel::Client.new(panel: panel, api_key: PanelRequestHelpers::API_KEY) }

  describe "#balance" do
    it "returns the balance as a BigDecimal with its currency" do
      stub_panel(url, action: "balance", fixture: "#{panel}/balance")

      expect(client.balance).to eq(SmmPanel::Balance.new(amount: BigDecimal("100.84292"), currency: "USD"))
    end
  end

  describe "#services" do
    it "returns every service with typed attributes" do
      stub_panel(url, action: "services", fixture: "#{panel}/services")

      followers, comments = client.services

      expect(followers).to have_attributes(
        id: 1, name: "Followers", type: "Default", category: "Instagram Followers",
        rate: BigDecimal("0.90"), min: 50, max: 10_000, statistics: nil
      )
      expect([followers.refill?, followers.cancel?]).to eq([true, false])
      expect(comments).to have_attributes(id: 2, type: "Custom Comments", rate: BigDecimal("8"))
      expect([comments.refill?, comments.cancel?]).to eq([false, true])
    end

    it "keeps the service as the panel sent it" do
      stub_panel(url, action: "services", fixture: "#{panel}/services")

      expect(client.services.first.raw).to include("name" => "Followers", "rate" => "0.90")
    end
  end

  describe "#add_order" do
    it "places the order and returns its ID" do
      stub_panel(url, action: "add", params: { service: 1, link: "https://example.com/p/1", quantity: 100 },
                      fixture: "#{panel}/add")

      expect(client.add_order(service: 1, link: "https://example.com/p/1", quantity: 100)).to eq(23_501)
    end

    it "sends the order type's own parameters, with lists one item per line" do
      params = { service: 2, link: "https://example.com/p/1", comments: "Nice!\nLove it" }
      stub_panel(url, action: "add", params: params, fixture: "#{panel}/add")

      expect(client.add_order(service: 2, link: "https://example.com/p/1", comments: ["Nice!", "Love it"]))
        .to eq(23_501)
    end
  end

  describe "#order_status" do
    before { stub_panel(url, action: "status", params: { orders: order_id }, fixture: "#{panel}/status") }

    context "when the panel knows the order" do
      let(:order_id) { 1 }

      it "returns the order's status" do
        expect(client.order_status(order_id)).to have_attributes(
          order_id: 1, status: :partial, charge: BigDecimal("0.27819"), start_count: 3572, remains: 157,
          currency: "USD"
        )
      end
    end

    context "when the panel does not know the order" do
      let(:order_id) { 10 }

      it "raises the panel's error" do
        expect { client.order_status(order_id) }.to raise_error(SmmPanel::ApiError, "Incorrect order ID")
      end
    end
  end

  describe "#order_statuses" do
    it "returns a status or a failure for each order" do
      stub_panel(url, action: "status", params: { orders: "1,10,100" }, fixture: "#{panel}/status")

      results = client.order_statuses([1, "10", 100])

      expect(results.keys).to eq([1, 10, 100])
      expect(results[1]).to have_attributes(status: :partial, success?: true)
      expect(results[10]).to eq(SmmPanel::Failure.new(id: 10, message: "Incorrect order ID"))
      expect(results[100]).to have_attributes(status: :in_progress, remains: 10)
    end
  end

  describe "#refill_order" do
    it "returns the accepted refill request" do
      stub_panel(url, action: "refill", params: { orders: 1 }, fixture: "#{panel}/refill")

      expect(client.refill_order(1)).to eq(SmmPanel::Refill.new(order_id: 1, refill_id: 987))
    end

    it "raises the panel's error when the refill is refused" do
      stub_panel(url, action: "refill", params: { orders: 3 }, fixture: "#{panel}/refill")

      expect { client.refill_order(3) }.to raise_error(SmmPanel::ApiError, "Refill days are over")
    end
  end

  describe "#refill_orders" do
    it "returns a refill or a failure for each order" do
      stub_panel(url, action: "refill", params: { orders: "1,2,3" }, fixture: "#{panel}/refill")

      expect(client.refill_orders([1, 2, 3])).to eq(
        1 => SmmPanel::Refill.new(order_id: 1, refill_id: 987),
        2 => SmmPanel::Failure.new(id: 2, message: "The order is not completed"),
        3 => SmmPanel::Failure.new(id: 3, message: "Refill days are over")
      )
    end
  end

  describe "#refill_status" do
    it "returns the refill's status" do
      stub_panel(url, action: "refill_status", params: { refills: 987 }, fixture: "#{panel}/refill_status")

      expect(client.refill_status(987)).to have_attributes(refill_id: 987, status: :completed, completed?: true)
    end

    it "raises the panel's error when the refill is unknown" do
      stub_panel(url, action: "refill_status", params: { refills: 988 }, fixture: "#{panel}/refill_status")

      expect { client.refill_status(988) }.to raise_error(SmmPanel::ApiError, "Refill not found")
    end
  end

  describe "#refill_statuses" do
    it "returns a status or a failure for each refill" do
      stub_panel(url, action: "refill_status", params: { refills: "987,988,989" }, fixture: "#{panel}/refill_status")

      expect(client.refill_statuses([987, 988, 989])).to eq(
        987 => SmmPanel::RefillStatus.new(refill_id: 987, status: :completed),
        988 => SmmPanel::Failure.new(id: 988, message: "Refill not found"),
        989 => SmmPanel::RefillStatus.new(refill_id: 989, status: :rejected)
      )
    end
  end

  describe "#cancel_order" do
    it "returns the accepted cancellation request" do
      stub_panel(url, action: "cancel", params: { orders: 1 }, fixture: "#{panel}/cancel")

      expect(client.cancel_order(1)).to eq(SmmPanel::Cancellation.new(order_id: 1, cancel_id: 654))
    end

    it "raises the panel's error when the cancellation is refused" do
      stub_panel(url, action: "cancel", params: { orders: 2 }, fixture: "#{panel}/cancel")

      expect { client.cancel_order(2) }.to raise_error(SmmPanel::ApiError, "Cancel unavailable. Try again later.")
    end
  end

  describe "#cancel_orders" do
    it "returns a cancellation or a failure for each order, in the requested order" do
      stub_panel(url, action: "cancel", params: { orders: "1,2" }, fixture: "#{panel}/cancel")

      expect(client.cancel_orders([1, 2]).to_a).to eq(
        [
          [1, SmmPanel::Cancellation.new(order_id: 1, cancel_id: 654)],
          [2, SmmPanel::Failure.new(id: 2, message: "Cancel unavailable. Try again later.")]
        ]
      )
    end
  end
end
