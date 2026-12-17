# frozen_string_literal: true

RSpec.describe SmmPanel::Panels do
  let(:custom_panel) do
    Class.new(SmmPanel::Panels::Base) do
      const_set(:BASE_URL, "https://custom.example/api/v2")
    end
  end

  after { described_class.instance_variable_get(:@registry).delete(:custom) }

  it "lets another panel speaking the standard API be added" do
    described_class.register(:custom, custom_panel)
    stub_request(:post, "https://custom.example/api/v2").with(body: { key: "key", action: "balance" })
                                                        .to_return(body: '{"balance": "9.5", "currency": "EUR"}')

    balance = SmmPanel::Client.new(panel: :custom, api_key: "key").balance

    expect(balance).to eq(SmmPanel::Balance.new(amount: BigDecimal("9.5"), currency: "EUR"))
  end

  it "refuses a class that does not implement the panel API" do
    expect { described_class.register(:custom, String) }.to raise_error(ArgumentError, /not a subclass/)
  end

  it "lists the registered panels" do
    expect(described_class.names).to include(:ytbot, :jap)
  end
end
