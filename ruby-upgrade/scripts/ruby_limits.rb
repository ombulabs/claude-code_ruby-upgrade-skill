#!/usr/bin/env ruby
# Lists the gems locked in a Gemfile.lock whose declared required_ruby_version
# excludes the target Ruby: the blockers Bundler would report one at a time
# during the relock, all at once and before the bump. Workflow 03 Step 1.
# It asks rubygems.org for each locked version's gemspec, so it needs network.
#
#   ruby ruby_limits.rb --target 3.2.11 [Gemfile.lock]
#   ruby ruby_limits.rb --self-test
#
# A gem that passes here can still break at runtime on the target Ruby;
# removed_api_scan.rb and the boot smoke test cover that. Runs on Ruby 1.9.3
# and later, standard library and RubyGems only.
require "rubygems"

def locked_gems(text)
  specs = []
  in_gem_section = false
  text.each_line do |line|
    in_gem_section = true if line =~ /\A(GEM|GIT|PATH)\s*\z/
    in_gem_section = false if line =~ /\A[A-Z]/ && line !~ /\A(GEM|GIT|PATH)\s*\z/
    next unless in_gem_section && line =~ /\A {4}([^ ]+) \(([^)]+)\)\s*\z/
    name, version = $1, $2
    platform = nil
    if version =~ /\A([\d.]+[\w.]*?)-([a-z0-9_]+-[a-z0-9_-]+|java|x86-mingw32|x64-mingw32)\z/
      version, platform = $1, $2
    end
    specs << [name, version, platform]
  end
  specs
end

def remote_requirement(name, version)
  dep = Gem::Dependency.new(name, "= #{version}")
  found, _errors = Gem::SpecFetcher.fetcher.spec_for_dependency(dep, false)
  spec = found.map { |pair| pair.first }.first
  spec && spec.required_ruby_version
end

def blockers(gems, target, lookup)
  target = Gem::Version.new(target)
  report = { :blocked => [], :unknown => [] }
  gems.each do |name, version, _platform|
    requirement = lookup.call(name, version)
    if requirement.nil?
      report[:unknown] << "#{name} #{version}"
    elsif !requirement.satisfied_by?(target)
      report[:blocked] << "#{name} #{version} requires Ruby #{requirement}"
    end
  end
  report
end

def self_test
  lock = "GEM\n  remote: https://rubygems.org/\n  specs:\n    nokogiri (1.15.7-x86_64-linux)\n      racc (~> 1.4)\n    racc (1.7.3)\n    old_gem (0.1.0)\n\nGIT\n  remote: https://example.com/x.git\n  specs:\n    vendored (2.0.0)\n\nPLATFORMS\n  ruby\n\nDEPENDENCIES\n  nokogiri\n"
  gems = locked_gems(lock)
  failures = []
  want = [["nokogiri", "1.15.7", "x86_64-linux"], ["racc", "1.7.3", nil], ["old_gem", "0.1.0", nil], ["vendored", "2.0.0", nil]]
  failures << "parse: #{gems.inspect}" unless gems == want
  table = { "nokogiri" => ">= 2.7", "racc" => ">= 2.5", "old_gem" => "< 3.0" }
  lookup = lambda { |name, _v| table[name] && Gem::Requirement.new(table[name]) }
  r = blockers(gems, "3.2.11", lookup)
  failures << "blocked: #{r[:blocked].inspect}" unless r[:blocked] == ["old_gem 0.1.0 requires Ruby < 3.0"]
  failures << "unknown: #{r[:unknown].inspect}" unless r[:unknown] == ["vendored 2.0.0"]
  failures.each { |f| puts "FAIL: #{f}" }
  puts failures.empty? ? "self-test: OK" : "self-test: #{failures.size} failure(s)"
  exit(failures.empty? ? 0 : 1)
end

self_test if ARGV.first == "--self-test"
abort("usage: ruby ruby_limits.rb --target X.Y.Z [Gemfile.lock] | --self-test") unless ARGV.first == "--target" && ARGV[1]
target = ARGV[1]
gems = locked_gems(File.read(ARGV[2] || "Gemfile.lock"))
report = blockers(gems, target, method(:remote_requirement))

puts "checked #{gems.size} locked gems against Ruby #{target}"
puts report[:blocked].empty? ? "no declared blocker" : report[:blocked]
puts "", "not found on rubygems.org (git, path or private gems; check by hand):", report[:unknown] unless report[:unknown].empty?
