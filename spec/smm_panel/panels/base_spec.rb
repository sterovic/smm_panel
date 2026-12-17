# frozen_string_literal: true

# Edge cases of the standard API, shared by every panel. Exercised through a
# JAP client; nothing here is specific to JAP.
RSpec.describe SmmPanel::Panels::Base do
  subject(:client) { SmmPanel::Client.new(panel: :jap, api_key: PanelRequestHelpers::API_KEY) }

  let(:url) { "https://justanotherpanel.com/api/v2" }

  describe "#add_order" do
    it "sends dates as day/month/year and leaves out parameters that are not given" do
      stub_panel(url, action: "add",
                      params: { service: 5, username: "someone", min: 10, max: 20, delay: 0, expiry: "05/03/2027" },
                      body: { order: 1 })

      order_id = client.add_order(service: 5, username: "someone", min: 10, max: 20, delay: 0,
                                  expiry: Date.new(2027, 3, 5))

      expect(order_id).to eq(1)
    end

    it "raises a ResponseError when the answer has no order ID" do
      stub_panel(url, action: "add", params: { service: 1, link: "x", quantity: 1 }, body: { status: "ok" })

      expect { client.add_order(service: 1, link: "x", quantity: 1) }
        .to raise_error(SmmPanel::ResponseError, /no order ID/)
    end

    it "raises the panel's refusal as an ApiError" do
      stub_panel(url, action: "add", params: { service: 1, link: "x", quantity: 1 },
                      body: { error: "Not enough funds on balance" })

      expect { client.add_order(service: 1, link: "x", quantity: 1) }
        .to raise_error(SmmPanel::ApiError, "Not enough funds on balance")
    end
  end

  describe "#balance" do
    it "raises a ResponseError when the answer has no balance" do
      stub_panel(url, action: "balance", body: { currency: "USD" })

      expect { client.balance }.to raise_error(SmmPanel::ResponseError, /no balance/)
    end
  end

  describe "#services" do
    it "raises a ResponseError when the answer is not a list" do
      stub_panel(url, action: "services", body: { services: [] })

      expect { client.services }.to raise_error(SmmPanel::ResponseError, /list of services/)
    end
  end

  describe "bulk calls" do
    it "accept up to 100 IDs" do
      stub_panel(url, action: "status", params: { orders: (1..100).to_a.join(",") }, body: {})

      expect(client.order_statuses((1..100).to_a).size).to eq(100)
    end

    it "reject more than 100 IDs without making a request" do
      expect { client.order_statuses((1..101).to_a) }.to raise_error(ArgumentError, /at most 100/)
    end

    it "reject an empty list" do
      expect { client.cancel_orders([]) }.to raise_error(ArgumentError, /at least one/)
    end

    it "reject IDs that are not integers" do
      expect { client.refill_orders(["12a"]) }.to raise_error(ArgumentError, /Invalid ID/)
    end

    it "send each ID once" do
      stub_panel(url, action: "status", params: { orders: "1,2" }, body: {})

      expect(client.order_statuses([1, "1", 2]).keys).to eq([1, 2])
    end

    it "return a failure for an ID the panel left out of its answer" do
      stub_panel(url, action: "cancel", params: { orders: "1,2" }, body: [{ order: 1, cancel: 7 }])

      expect(client.cancel_orders([1, 2])[2]).to eq(
        SmmPanel::Failure.new(id: 2, message: "The panel returned no result for 2")
      )
    end

    it "raise a ResponseError for an item of unexpected shape" do
      stub_panel(url, action: "cancel", params: { orders: "1" }, body: [{ order: 1, cancel: "pending" }])

      expect { client.cancel_orders([1]) }.to raise_error(SmmPanel::ResponseError, /Unexpected answer/)
    end

    it "raise a ResponseError for an answer that is not a list" do
      stub_panel(url, action: "refill", params: { orders: "1" }, body: "queued")

      expect { client.refill_orders([1]) }.to raise_error(SmmPanel::ResponseError, /Expected a list/)
    end
  end

  describe "single-ID calls" do
    it "accept a lone item instead of a one-item list" do
      stub_panel(url, action: "refill", params: { orders: 1 }, body: { order: "1", refill: 5 })

      expect(client.refill_order("1")).to eq(SmmPanel::Refill.new(order_id: 1, refill_id: 5))
    end

    it "raise a ResponseError when the panel leaves the ID out of its answer" do
      stub_panel(url, action: "status", params: { orders: 1 }, body: {})

      expect { client.order_status(1) }.to raise_error(SmmPanel::ResponseError, /no result for 1/)
    end
  end
end
