#!/usr/bin/env ruby
# Grades every run of an eval iteration against the assertions in
# evals/evals.json and writes grading.json next to each run's outputs, in the
# shape skill-creator's viewer and aggregate_benchmark.py read.
#
#   ruby evals/grade.rb WORKSPACE/iteration-N
#
# Each assertion is a list of regexps that must all match somewhere in the
# run's output file (case-insensitive), or, with "same_line", all on one line.
require "json"

# Outputs are UTF-8 markdown; do not depend on the caller's locale.
Encoding.default_external = Encoding::UTF_8

EVALS = JSON.parse(File.read(File.expand_path("evals.json", __dir__)))["evals"]

def check(text, assertion)
  patterns = assertion["all"].map { |p| Regexp.new(p, Regexp::IGNORECASE) }
  if assertion["same_line"]
    line = text.each_line.find { |l| patterns.all? { |re| l =~ re } }
    [!line.nil?, line ? "line: #{line.strip[0, 200]}" : "no single line matches #{assertion["all"].inspect}"]
  else
    missing = patterns.reject { |re| text =~ re }
    if missing.empty?
      first = text[patterns.first].to_s
      [true, "found #{patterns.size} pattern(s), first: #{first[0, 120].inspect}"]
    else
      [false, "missing: #{missing.map(&:source).inspect}"]
    end
  end
end

iteration = ARGV.fetch(0)
EVALS.each do |ev|
  # Layout: eval-NAME/<configuration>/run-N/outputs/<output_file>
  Dir.glob(File.join(iteration, "eval-#{ev["name"]}", "*", "run-*")).select { |d| File.directory?(d) }.sort.each do |run|
    output = File.join(run, "outputs", ev["output_file"])
    text = File.exist?(output) ? File.read(output) : ""
    expectations = ev["assertions"].map do |a|
      passed, evidence = text.empty? ? [false, "#{ev["output_file"]} was not written"] : check(text, a)
      { "text" => a["text"], "passed" => passed, "evidence" => evidence }
    end
    passed = expectations.count { |e| e["passed"] }
    grading = {
      "expectations" => expectations,
      "summary" => { "passed" => passed, "failed" => expectations.size - passed, "total" => expectations.size,
                     "pass_rate" => expectations.empty? ? 0.0 : (passed.to_f / expectations.size).round(2) },
    }
    File.write(File.join(run, "grading.json"), JSON.pretty_generate(grading))
    puts "#{ev["name"]}/#{run.split("/").last(2).join("/")}: #{passed}/#{expectations.size}"
  end
end
