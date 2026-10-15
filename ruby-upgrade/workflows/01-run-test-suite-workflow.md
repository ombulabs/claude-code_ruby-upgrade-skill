# Workflow 01: Run Test Suite

**Purpose:** Establish the suite's baseline before touching anything Ruby-version-related.

**When to use:** MANDATORY FIRST STEP, after Workflow 00. No upgrade work starts before the baseline is recorded.

## Inputs

- `Gemfile`, `spec/` and `test/` directories

## Outputs

- The exact test command
- Baseline result: total, passing, failing, pending, wall-clock time

## Gates (must be true before the next workflow that runs)

- The suite runs, and its result is recorded as the baseline. With no runnable suite, `references/no-test-suite-smoke-reference.md` ran and the user accepted partial confidence.

## Step 1: Detect the Test Framework

```bash
grep -E "^\s*gem\s+[\"']rspec" Gemfile
grep -E "^\s*gem\s+[\"']minitest" Gemfile
test -f .rspec
test -d spec
test -d test
```

An app can have both RSpec and Minitest present (e.g. a legacy Minitest suite alongside a newer RSpec one, mid-migration) — run both if both have actual test files, not just gem entries.

## Step 2: Confirm Runnable Test Files Exist

Gem presence alone is not proof of a runnable suite — `minitest` in particular ships as a transitive dependency of common libraries even when no test file exists.

```bash
test -d spec && find spec -name "*_spec.rb" | grep -q .
test -d test && find test -name "*_test.rb" | grep -q .
```

If neither finds a file, treat the app as having **no runnable suite** and go to `references/no-test-suite-smoke-reference.md` instead of this workflow's remaining steps.

## Step 3: Run the Suite

```bash
bundle exec rspec
# or
bundle exec rails test
# or, for a non-Rails app:
bundle exec rake test
```

Capture: total examples/tests, passing, failing, pending/skipped, and the wall-clock time (useful later to sanity-check that a re-run after the version bump isn't drastically slower or faster in a way that suggests something didn't actually run).

## Step 4: Gate on the Result

- **All green:** record the baseline (test count, pass count) and proceed to Workflow 02 (`workflows/02-resolve-deprecation-warnings-workflow.md`).
- **Any failure:** STOP. Do not proceed with any upgrade work. Report the failing tests to the user and offer to help fix them first. A red baseline makes every later step's pass/fail signal meaningless — a test that fails after the Ruby bump might have already been failing before it, and there's no way to tell without a clean starting point.

## Step 5: Re-run at Every Later Gate

This same command is the gate at the end of Workflow 02 (after fixing deprecation warnings, before touching the Gemfile), after Workflow 05 (the boot on the target Ruby), and in Workflow 06 (the fix-and-verify loop). Re-run it exactly the same way each time so the results are comparable — don't switch from a full suite run to a subset partway through the upgrade.
