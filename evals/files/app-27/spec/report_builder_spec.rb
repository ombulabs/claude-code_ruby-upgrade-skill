require_relative "../lib/report_builder"

RSpec.describe ReportBuilder do
  subject(:builder) { described_class.new("config/settings.yml") }

  it "builds report URLs" do
    expect(builder.report_url("may 2021")).to eq("https://reports.example.com/reports/may%202021")
  end

  it "explains a missing row" do
    expect { nil.total }.to raise_error(NoMethodError, "undefined method `total' for nil:NilClass")
  end

  it "builds rows" do
    expect(builder.rows([["A1", 3]]).first.to_a).to eq([{ sku: "A1", total: 3 }, nil])
  end
end
