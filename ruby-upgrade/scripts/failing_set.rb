#!/usr/bin/env ruby
# Pins and compares the set of failing RSpec examples, for an upgrade that
# starts from a red suite (Workflow 01 Step 5). Comparing counts is not
# enough: two runs can both fail 345 examples and not the same 345.
#
#   bundle exec rspec --format json --out run.json
#   ruby failing_set.rb record run.json baseline.txt   # pin the baseline
#   ruby failing_set.rb compare run.json baseline.txt  # gate a later run
#   ruby failing_set.rb --self-test
#
# The baseline file holds the example count on its first line and one
# failing example id per line after it. `compare` exits 1 when an example
# fails that the baseline did not, or when fewer examples ran.
# Runs on Ruby 1.9.3 and later, standard library only.
require "json"

def load_run(path)
  examples = JSON.parse(File.read(path))["examples"] || []
  failing = examples.select { |e| e["status"] == "failed" }.map { |e| example_id(e) }
  [examples.size, failing.uniq.sort]
end

# rspec 3 gives an "id" ("./spec/a_spec.rb[1:2]"); rspec 2 does not, so fall
# back to file, line and full description.
def example_id(e)
  e["id"] || "#{e["file_path"]}:#{e["line_number"]} #{e["full_description"]}"
end

def write_baseline(path, count, failing)
  File.open(path, "w") { |f| f.puts(count); failing.each { |id| f.puts(id) } }
end

def read_baseline(path)
  lines = File.read(path).split("\n")
  [lines.first.to_i, lines.drop(1)]
end

def compare(run_count, run_failing, base_count, base_failing)
  {
    :new_failures => run_failing - base_failing,
    :now_passing => base_failing - run_failing,
    :run_count => run_count,
    :base_count => base_count,
  }
end

def report(r)
  out = ["examples: #{r[:run_count]} (baseline #{r[:base_count]})"]
  out << "WARNING: fewer examples ran than in the baseline" if r[:run_count] < r[:base_count]
  out << "new failures (#{r[:new_failures].size}):" unless r[:new_failures].empty?
  r[:new_failures].each { |id| out << "  #{id}" }
  out << "baseline failures now passing (#{r[:now_passing].size}), check each is a fix:" unless r[:now_passing].empty?
  r[:now_passing].each { |id| out << "  #{id}" }
  out << "same failing set as the baseline" if r[:new_failures].empty? && r[:now_passing].empty?
  out.join("\n")
end

def ok?(r)
  r[:new_failures].empty? && r[:run_count] >= r[:base_count]
end

def self_test
  require "tmpdir"
  ex = lambda { |id, status| { "id" => id, "status" => status } }
  base = { "examples" => [ex.call("a[1:1]", "failed"), ex.call("a[1:2]", "passed"), ex.call("b[1:1]", "failed")] }
  same = { "examples" => [ex.call("a[1:1]", "failed"), ex.call("a[1:2]", "passed"), ex.call("b[1:1]", "failed")] }
  worse = { "examples" => [ex.call("a[1:1]", "passed"), ex.call("a[1:2]", "failed"), ex.call("b[1:1]", "failed")] }
  fewer = { "examples" => [ex.call("a[1:1]", "failed"), ex.call("b[1:1]", "failed")] }
  rspec2 = { "examples" => [{ "file_path" => "./spec/c_spec.rb", "line_number" => 3, "full_description" => "C works", "status" => "failed" }] }
  failures = []
  Dir.mktmpdir do |dir|
    write = lambda { |name, data| path = File.join(dir, name); File.open(path, "w") { |f| f.write(JSON.generate(data)) }; path }
    baseline = File.join(dir, "baseline.txt")
    count, failing = load_run(write.call("base.json", base))
    write_baseline(baseline, count, failing)
    bc, bf = read_baseline(baseline)
    failures << "baseline round trip" unless [bc, bf] == [3, ["a[1:1]", "b[1:1]"]]
    r = compare(*(load_run(write.call("same.json", same)) + [bc, bf]))
    failures << "same set should pass" unless ok?(r) && r[:now_passing].empty?
    r = compare(*(load_run(write.call("worse.json", worse)) + [bc, bf]))
    failures << "new failure should fail" if ok?(r) || r[:new_failures] != ["a[1:2]"] || r[:now_passing] != ["a[1:1]"]
    r = compare(*(load_run(write.call("fewer.json", fewer)) + [bc, bf]))
    failures << "fewer examples should fail" if ok?(r)
    failures << "rspec 2 id" unless load_run(write.call("r2.json", rspec2))[1] == ["./spec/c_spec.rb:3 C works"]
  end
  failures.each { |f| puts "FAIL: #{f}" }
  puts failures.empty? ? "self-test: OK" : "self-test: #{failures.size} failure(s)"
  exit(failures.empty? ? 0 : 1)
end

command, run_json, baseline = ARGV
case command
when "--self-test"
  self_test
when "record"
  abort("usage: ruby failing_set.rb record RUN.json BASELINE.txt") unless baseline
  count, failing = load_run(run_json)
  write_baseline(baseline, count, failing)
  puts "pinned #{failing.size} failing of #{count} examples in #{baseline}"
when "compare"
  abort("usage: ruby failing_set.rb compare RUN.json BASELINE.txt") unless baseline
  r = compare(*(load_run(run_json) + read_baseline(baseline)))
  puts report(r)
  exit(ok?(r) ? 0 : 1)
else
  abort("usage: ruby failing_set.rb record|compare RUN.json BASELINE.txt | --self-test")
end
