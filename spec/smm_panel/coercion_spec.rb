# frozen_string_literal: true

RSpec.describe SmmPanel::Coercion do
  describe ".decimal" do
    it "reads money without losing precision" do
      expect(described_class.decimal("0.27819")).to eq(BigDecimal("0.27819"))
    end

    it "returns nil for a missing or unreadable value" do
      expect([nil, "", "n/a", {}].map { described_class.decimal(_1) }).to all(be_nil)
    end
  end

  describe ".integer" do
    it "reads integers sent as numbers or strings" do
      expect([12, "12", " 12 ", 12.0, "012"].map { described_class.integer(_1) }).to all(eq(12))
    end

    it "does not round or guess" do
      expect([12.5, "12.5", "12a", nil, true].map { described_class.integer(_1) }).to all(be_nil)
    end
  end

  describe ".boolean" do
    it "reads the forms panels send" do
      expect([true, 1, "1", "true", false, 0, "0", "false", nil].map { described_class.boolean(_1) })
        .to eq([true, true, true, true, false, false, false, false, nil])
    end
  end
end
