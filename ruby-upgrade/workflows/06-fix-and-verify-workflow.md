# Workflow 06: Fix and Verify

**Purpose:** Turn the boot fixes from Workflow 05 and the remaining test failures into a suite that meets Workflow 01's baseline on the target Ruby.

**When to use:** After Workflow 05's boot smoke test passes.

## Inputs

- Workflow 01's baseline (test command and result)
- Workflow 05's fix list

## Outputs

- A suite result on the target Ruby that matches Workflow 01's baseline
- The behavior checks outside the suite, compared with the previous Ruby
- The fixes applied, one line each, for the upgrade report

## Gates (must be true before the next workflow that runs)

- The suite on the target Ruby meets the baseline recorded in Workflow 01, run with the same command.
- The checks outside the suite (Step 4) show no new difference from the previous Ruby, or each difference is explained.

## Step 1: Run the full suite on the target Ruby

Use exactly the command Workflow 01 recorded, so the results compare.

## Step 2: Fix each new failure

For each failure that the baseline did not have, read the error, find what the target Ruby changed (the hop's guide in `version-guides/`, then `references/known-gotchas-reference.md`), fix it, and re-run that file.

## Step 3: Repeat until the suite meets the baseline

Re-run the full suite after each batch of fixes. If a fix needs a gem bump, go back through Workflow 04 Step 3 so the lockfile stays resolvable, and repeat its Step 4 diff.

## Step 4: Compare what the suite does not cover

A suite, especially a legacy one, reaches only part of the app. Run the same checks on the previous Ruby and on the target, and compare:

- **Boot paths:** console, server, a background worker, a login with a seed user.
- **A route crawl:** request every GET route without dynamic segments (in Rails, from `bin/rails routes`), logged in where needed, and compare the status of each path between the two Rubies. A path that changes from 200 to 500 is a finding even when the suite is green. Send nothing but GETs, leave out routes that call external services, and run it against a disposable database: a GET can still write (in one legacy app, opening a `new` form inserted 101 rows each time).
- **Build output:** the production asset build should produce the same files; diff them.

## Step 5: Leave the next hop's warnings alone

Deprecation warnings that appear only now, and that describe removals in the minor *after* the target, belong to the next hop's Workflow 02. Note them; do not widen this hop to fix them.
