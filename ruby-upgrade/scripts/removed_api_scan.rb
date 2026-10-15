#!/usr/bin/env ruby
# Greps the app (and, with --bundle, every installed gem) for Ruby APIs that
# a hop removes, so gems that will break at boot are known before the bump.
# A gem's required_ruby_version says nothing about these; only its code does.
# Workflow 03.
#
#   ruby removed_api_scan.rb --to 3.2                 # from the running Ruby to 3.2
#   ruby removed_api_scan.rb --from 2.7 --to 3.3 --bundle
#   ruby removed_api_scan.rb --to 3.0 app lib vendor/gems
#   ruby removed_api_scan.rb --self-test
#
# Each hit names the Ruby that removes the API and the guide entry with the
# fix. Grep finds candidates, not proof: read each hit. Runs on Ruby 1.9.3
# and later, standard library only.
require "optparse"

# [what, Ruby that breaks it, regexp, where the fix is]
CHECKS = [
  ["iconv removed", "2.0", /require\s*\(?\s*['"]iconv['"]|\bIconv\b/, "upgrade-1.9.3-to-2.0.md"],
  ["curses removed", "2.1", /require\s*\(?\s*['"]curses['"]/, "upgrade-2.0-to-2.1.md"],
  ["digest/hmac and dl removed", "2.2", /require\s*\(?\s*['"](digest\/hmac|dl)['"]/, "upgrade-2.1-to-2.2.md"],
  ["circular default argument means nil", "2.2", /def\s+[\w.]+[\s(].*\b(\w+)\s*=\s*\1\b/, "upgrade-2.1-to-2.2.md"],
  ["mathn removed", "2.5", /require\s*\(?\s*['"]mathn['"]/, "upgrade-2.4-to-2.5.md"],
  ["Logger.new with a pipe", "2.5", /Logger\.new\(\s*['"]\|/, "upgrade-2.4-to-2.5.md"],
  ["BigDecimal.new removed", "2.7", /\bBigDecimal\.new\b/, "upgrade-2.6-to-2.7.md"],
  ["circular default argument is a syntax error", "2.7", /def\s+[\w.]+[\s(].*\b(\w+)\s*=\s*\1\b/, "upgrade-2.6-to-2.7.md"],
  ["URI.escape / URI.unescape removed", "3.0", /\bURI\.(un)?escape\b/, "upgrade-2.7-to-3.0.md"],
  ["Proc.new without a block", "3.0", /\bProc\.new\s*$/, "upgrade-2.7-to-3.0.md"],
  ["YAML.load is safe_load (Psych 4)", "3.1", /\b(YAML|Psych)\.load(_file)?\b/, "upgrade-3.0-to-3.1.md"],
  ["File.exists? / Dir.exists? removed", "3.2", /\b(File|Dir)\.exists\?/, "upgrade-3.1-to-3.2.md"],
  ["Fixnum / Bignum removed", "3.2", /\b(Fixnum|Bignum)\b/, "upgrade-3.1-to-3.2.md"],
  ["taint / trust methods removed", "3.2", /\.(un)?(taint|trust)\b|\.(tainted|untrusted)\?/, "upgrade-3.1-to-3.2.md"],
  ["Random::DEFAULT removed", "3.2", /\bRandom::DEFAULT\b/, "upgrade-3.1-to-3.2.md"],
  ["lambda without a literal block", "3.3", /\blambda\s*\(\s*&/, "upgrade-3.2-to-3.3.md"],
  ["DidYouMean::SPELL_CHECKERS writers removed", "3.4", /SPELL_CHECKERS\s*(\.merge!|\[[^\]]*\]\s*=[^=])/, "upgrade-3.3-to-3.4.md"],
  ["Net::HTTP *Code constants removed", "3.4", /\bNet::HTTP(Success|Retriable|ClientError|ServerError|FatalError|Redirection|Information)Code\b/, "upgrade-3.3-to-3.4.md"],
  ["process creation with a leading |", "4.0", /\b(open|read|readlines|foreach|write|binread)\(\s*['"]\|/, "upgrade-3.4-to-4.0.md"],
].freeze

def minor(version)
  Gem::Version.new(version.to_s.split(".").first(2).join("."))
end

def selected_checks(from, to)
  CHECKS.select { |_, removed_in, _, _| minor(removed_in) > minor(from) && minor(removed_in) <= minor(to) }
end

def ruby_files(paths)
  paths.map do |path|
    if File.directory?(path)
      # A gem's own spec and test files are not loaded by the app.
      Dir.glob(File.join(path, "**", "{*.rb,*.rake,*.gemspec,Rakefile}")).reject { |f| f =~ %r{/gems/[^/]+/(spec|test)/} }
    elsif File.file?(path)
      [path]
    else
      []
    end
  end.flatten.uniq.sort
end

def scan(files, checks)
  hits = Hash.new { |h, k| h[k] = [] }
  files.each do |file|
    content = File.open(file, "rb") { |f| f.read }
    next if content.include?("\0") # binary
    content.force_encoding("BINARY")
    content.each_line.with_index(1) do |line, number|
      next if line =~ /\A\s*#/
      checks.each do |check|
        hits[check] << "#{file}:#{number}: #{line.strip[0, 120]}" if line =~ check[2]
      end
    end
  end
  hits
end

def bundle_paths
  out = `bundle show --paths 2>/dev/null`
  $?.success? ? out.split("\n") : abort("`bundle show --paths` failed: run from the app, with its bundle installed")
end

def self_test
  require "tmpdir"
  failures = []
  Dir.mktmpdir do |dir|
    File.open(File.join(dir, "a.rb"), "w") do |f|
      f.puts 'x = URI.escape(path)', 'File.exists?(p)', 'n.is_a?(Fixnum)', 'def declension(a, b, count=count)',
             '# File.exists?(commented)', 'BigDecimal.new("1")', 'DidYouMean::SPELL_CHECKERS.merge!(x)', 'IO.read("|ls")',
             'File.exist?(p)', 'BigDecimal("1")', 'lambda(&blk)', 'lambda { }'
    end
    hits = scan(ruby_files([dir]), CHECKS)
    found = lambda { |label| hits.keys.find { |c| c[0] == label } }
    {
      "URI.escape / URI.unescape removed" => 1, "File.exists? / Dir.exists? removed" => 1, "Fixnum / Bignum removed" => 1,
      "circular default argument means nil" => 1, "circular default argument is a syntax error" => 1, "BigDecimal.new removed" => 1, "DidYouMean::SPELL_CHECKERS writers removed" => 1,
      "process creation with a leading |" => 1, "lambda without a literal block" => 1,
    }.each do |label, count|
      check = found.call(label)
      failures << "#{label}: #{check ? hits[check].size : 0} hits, want #{count}" unless check && hits[check].size == count
    end
    labels = selected_checks("2.7", "3.2").map(&:first)
    failures << "range 2.7..3.2 should include 3.0 and 3.2 removals" unless labels.include?("URI.escape / URI.unescape removed") && labels.include?("Fixnum / Bignum removed")
    failures << "range 2.7..3.2 should exclude 2.7 and 3.3 removals" if labels.include?("BigDecimal.new removed") || labels.include?("lambda without a literal block")
  end
  failures.each { |f| puts "FAIL: #{f}" }
  puts failures.empty? ? "self-test: OK" : "self-test: #{failures.size} failure(s)"
  exit(failures.empty? ? 0 : 1)
end

options = { :from => RUBY_VERSION, :to => nil, :bundle => false }
OptionParser.new do |o|
  o.banner = "usage: ruby removed_api_scan.rb --to X.Y [--from X.Y] [--bundle] [PATH ...] | --self-test"
  o.on("--from VERSION", "Ruby the app runs now (default: this Ruby)") { |v| options[:from] = v }
  o.on("--to VERSION", "target Ruby") { |v| options[:to] = v }
  o.on("--bundle", "also scan every gem in the bundle") { options[:bundle] = true }
  o.on("--self-test") { self_test }
end.parse!

abort("--to is required (see --help)") unless options[:to]
checks = selected_checks(options[:from], options[:to])
abort("nothing in this scan is removed between #{options[:from]} and #{options[:to]}") if checks.empty?

paths = ARGV.empty? ? %w[app lib config].select { |p| File.directory?(p) } : ARGV
paths += bundle_paths if options[:bundle]
hits = scan(ruby_files(paths), checks)

puts "Ruby #{options[:from]} -> #{options[:to]}: #{checks.size} checks over #{paths.size} path(s)"
checks.each do |check|
  label, removed_in, _, guide = check
  next if hits[check].empty?
  puts "", "#{label} (breaks on #{removed_in}; fix: version-guides/#{guide})"
  hits[check].each { |h| puts "  #{h}" }
end
puts "", "no hits" if hits.values.all?(&:empty?)
