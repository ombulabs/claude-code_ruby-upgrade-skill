# Workflow 06: Fix and Verify

**Purpose:** Turn the boot fixes from Workflow 05 and the remaining test failures into a suite that meets Workflow 01's baseline on the target Ruby.

**When to use:** After Workflow 05's boot smoke test passes.

## Inputs

- Workflow 01's baseline (test command and result)
- Workflow 05's fix list

## Outputs

- A suite result on the target Ruby that matches Workflow 01's baseline
- The fixes applied, one line each, for the upgrade report

## Gates (must be true before the next workflow that runs)

- The suite on the target Ruby meets the baseline recorded in Workflow 01, run with the same command.

## Step 1: Run the full suite on the target Ruby

Use exactly the command Workflow 01 recorded, so the results compare.

## Step 2: Fix each new failure

For each failure that the baseline did not have, read the error, find what the target Ruby changed (the hop's guide in `version-guides/`, then `references/known-gotchas-reference.md`), fix it, and re-run that file.

## Step 3: Repeat until the suite meets the baseline

Re-run the full suite after each batch of fixes. If a fix needs a gem bump, go back through Workflow 04 Step 2 so the lockfile stays resolvable.

## Step 4: Leave the next hop's warnings alone

Deprecation warnings that appear only now, and that describe removals in the minor *after* the target, belong to the next hop's Workflow 02. Note them; do not widen this hop to fix them.
