#!/usr/bin/env ruby
# Lists every gem whose locked version differs between two Gemfile.lock
# files: changed, added and removed. A relock can move gems nobody asked to
# move (through a shared dependency), and a plain `git diff` of the lockfile
# buries them in noise. Workflow 04 Step 4.
#
#   ruby lock_diff.rb OLD_LOCK NEW_LOCK
#   ruby lock_diff.rb --git REF [Gemfile.lock]   # REF's lockfile vs the working copy
#   ruby lock_diff.rb --self-test
#
# Runs on Ruby 1.9.3 and later, standard library only.

def locked_versions(text)
  versions = {}
  text.each_line do |line|
    # Gem specs sit four spaces deep under each source's "specs:" block.
    next unless line =~ /\A {4}([^ ]+) \(([^)]+)\)\s*\z/
    versions[$1] = $2
  end
  versions
end

def diff(old_text, new_text)
  old_v = locked_versions(old_text)
  new_v = locked_versions(new_text)
  changed = (old_v.keys & new_v.keys).select { |n| old_v[n] != new_v[n] }.sort
  {
    :changed => changed.map { |n| [n, old_v[n], new_v[n]] },
    :added => (new_v.keys - old_v.keys).sort.map { |n| [n, new_v[n]] },
    :removed => (old_v.keys - new_v.keys).sort.map { |n| [n, old_v[n]] },
  }
end

def report(result)
  lines = []
  result[:changed].each { |n, a, b| lines << "changed  #{n} #{a} -> #{b}" }
  result[:added].each { |n, v| lines << "added    #{n} #{v}" }
  result[:removed].each { |n, v| lines << "removed  #{n} #{v}" }
  lines << "no locked version changed" if lines.empty?
  lines.join("\n")
end

def self_test
  old_lock = "GEM\n  remote: https://rubygems.org/\n  specs:\n    i18n (0.6.11)\n    activemerchant (1.43.3)\n      i18n (~> 0.5)\n    rake (10.4.2)\n\nPLATFORMS\n  ruby\n"
  new_lock = "GEM\n  remote: https://rubygems.org/\n  specs:\n    i18n (1.8.11)\n    activemerchant (1.78.0)\n      i18n (>= 0.6.9)\n    nokogiri (1.15.7-x86_64-linux)\n\nPLATFORMS\n  ruby\n"
  r = diff(old_lock, new_lock)
  checks = [
    [r[:changed], [["activemerchant", "1.43.3", "1.78.0"], ["i18n", "0.6.11", "1.8.11"]]],
    [r[:added], [["nokogiri", "1.15.7-x86_64-linux"]]],
    [r[:removed], [["rake", "10.4.2"]]],
    [diff(old_lock, old_lock)[:changed], []],
  ]
  failed = checks.reject { |got, want| got == want }
  failed.each { |got, want| puts "FAIL: got #{got.inspect}, want #{want.inspect}" }
  puts failed.empty? ? "self-test: OK" : "self-test: #{failed.size} failure(s)"
  exit(failed.empty? ? 0 : 1)
end

case ARGV[0]
when "--self-test"
  self_test
when "--git"
  ref = ARGV[1] or abort("usage: ruby lock_diff.rb --git REF [Gemfile.lock]")
  path = ARGV[2] || "Gemfile.lock"
  old_text = `git show #{ref}:#{path}`
  abort("git show #{ref}:#{path} failed") unless $?.success?
  puts report(diff(old_text, File.read(path)))
else
  abort("usage: ruby lock_diff.rb OLD_LOCK NEW_LOCK | --git REF [Gemfile.lock] | --self-test") unless ARGV.size == 2
  puts report(diff(File.read(ARGV[0]), File.read(ARGV[1])))
end
