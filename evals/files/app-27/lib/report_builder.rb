require "uri"
require "yaml"
require "csv"
require "open-uri"
require "active_support/all"

# Builds the nightly sales report and mails it.
class ReportBuilder
  Row = Struct.new(:sku, :total)

  def initialize(settings_path = "config/settings.yml")
    @settings = YAML.load_file(settings_path)
  end

  def report_url(name)
    URI.escape("#{@settings['production']['base_url']}/reports/#{name}")
  end

  def fetch_rates
    open(@settings["production"]["rates_url"]).read
  end

  def archive_exists?(path)
    File.exists?(path)
  end

  def rows(raw)
    raw.map { |sku, total| Row.new(sku: sku, total: total) }
  end

  def quantity?(value)
    value.is_a?(Fixnum)
  end

  def formatter(&block)
    lambda(&block)
  end

  def to_csv(rows)
    CSV.generate { |csv| rows.each { |r| csv << [r.sku, r.total] } }
  end
end
