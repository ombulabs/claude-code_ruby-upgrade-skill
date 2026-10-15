# Workflow 01: Run Test Suite

**Purpose:** Establish the suite's baseline before touching anything Ruby-version-related.

**When to use:** MANDATORY FIRST STEP, after Workflow 00. No upgrade work starts before the baseline is recorded.

## Inputs

- `Gemfile`, `spec/` and `test/` directories

## Outputs

- The exact test command
- Baseline result: total, passing, failing, pending, wall-clock time
- The pinned failing set, when the user accepts a red baseline (Step 5)

## Gates (must be true before the next workflow that runs)

- The suite runs, and its result is recorded as the baseline: green, or a failing set pinned as Step 5 describes and accepted by the user. With no runnable suite, `references/no-test-suite-smoke-reference.md` ran and the user accepted partial confidence.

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
- **Any failure:** STOP. Report the failing tests to the user and offer to help fix them first. A red suite hides the upgrade's own failures among the old ones.
- **The user decides to upgrade on a red suite** (common in legacy apps, where the suite has failed for years and fixing it is its own project): pin the failing set (Step 5) and gate every later run on it.

## Step 5: Pin a Failing Baseline

A failing set is only a usable gate if it is the same on every run.

1. Run the suite twice in a row with the same seed. If the failing examples differ, find the nondeterminism before anything else: a cache the test environment shares with development (use `:null_store` in test), an order dependency (a fixed order or `--seed` while pinning), time or time zone dependence, or data left over from an earlier run (reset the test database before each run).
2. Save the IDs of the failing examples, not just the count: two runs can both have 345 failures and not the same 345.
3. From now on the gate is: no example fails that the baseline did not, and every baseline failure that starts passing is noted (it may be a fix, or a test that stopped running).

With RSpec (2.14 or later), `scripts/failing_set.rb` does steps 2 and 3:

```bash
bundle exec rspec --format json --out run.json
ruby <skill-dir>/scripts/failing_set.rb record run.json baseline.txt
# at every later gate
ruby <skill-dir>/scripts/failing_set.rb compare run.json baseline.txt
```

`compare` exits non-zero on a new failure or when fewer examples ran.

Keep the count of examples in the baseline too. A hop that loses examples silently (a spec file that no longer loads, a suite that stops early) can "pass" the failing-set gate.

## Step 6: Re-run at Every Later Gate

This same command is the gate at the end of Workflow 02 (after fixing deprecation warnings, before touching the Gemfile), after Workflow 05 (the boot on the target Ruby), and in Workflow 06 (the fix-and-verify loop). Re-run it exactly the same way each time so the results are comparable — don't switch from a full suite run to a subset partway through the upgrade.
