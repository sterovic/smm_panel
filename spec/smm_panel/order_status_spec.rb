# frozen_string_literal: true

RSpec.describe SmmPanel::OrderStatus do
  def status_for(label)
    described_class.from_api(1, "status" => label)
  end

  it "understands each status label" do
    expect(["Pending", "In progress", "Processing", "Completed", "Partial", "Canceled"].map { status_for(_1).status })
      .to eq(%i[pending in_progress processing completed partial canceled])
  end

  it "accepts the British spelling of canceled" do
    expect(status_for("Cancelled")).to be_canceled
  end

  it "keeps an unknown label readable" do
    expect(status_for("On hold").status).to eq(:on_hold)
  end

  describe "#finished?" do
    it "is true once the order can no longer change" do
      expect(%w[Completed Partial Canceled].map { status_for(_1).finished? }).to all(be(true))
    end

    it "is false while the order is running" do
      expect(["Pending", "In progress", "Processing"].map { status_for(_1).finished? }).to all(be(false))
    end
  end
end
