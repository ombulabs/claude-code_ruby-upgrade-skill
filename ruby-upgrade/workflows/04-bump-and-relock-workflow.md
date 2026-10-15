# Workflow 04: Bump and Relock

**Purpose:** Move the app to the target Ruby and get a lockfile that resolves on it, so Workflow 05 can boot it.

**When to use:** After Workflow 03's audit, once every known blocker has a planned resolution.

## Inputs

- Workflow 03's blocker list
- The target version: the latest patch of the next minor (`references/ruby-patch-versions-reference.md`)

## Outputs

- `Gemfile` / `.ruby-version` (and the image, if the app runs in Docker) on the target Ruby
- A `Gemfile.lock` that resolves on the target Ruby
- The list of every gem whose locked version changed, each one intended

## Gates (must be true before the next workflow that runs)

- `bundle install` succeeds on the target Ruby.
- Every gem version that changed in `Gemfile.lock` was meant to change.

## Step 1: Land what runs on both Rubies first

Gem bumps, code fixes for the warnings Workflow 02 found, a base image or Bundler move: anything that also works on the current Ruby goes in its own commit before the bump, verified on the current Ruby against the baseline. The bump commit then carries only what has to move with the Ruby, and a failure after it has fewer suspects.

## Step 2: Bump the pin

```ruby
# Gemfile
ruby "3.0.7"  # was "2.7.8": one minor at a time, latest patch of the target minor
```

Bump `.ruby-version` (and the `Dockerfile` base image, if any) to the same version. The remaining pins (CI, `.tool-versions`) are reconciled in Workflow 07.

## Step 3: Relock on the target Ruby

```bash
bundle lock
bundle install
```

If `bundle lock` reports a conflict, it names the blocking gem and its requirement directly: resolve it as Workflow 03 Step 5 describes, then retry.

## Step 4: Diff every locked version

Compare every gem version in `Gemfile.lock` before and after, not only the gems you meant to change:

```bash
ruby <skill-dir>/scripts/lock_diff.rb --git HEAD Gemfile.lock
```

`scripts/lock_diff.rb` lists every gem whose locked version changed, was added or was removed; it also takes two lockfile paths.

A bump can move a gem you did not touch through a shared dependency. In one upgrade, moving i18n for Psych 4 also moved a payment gem across 35 minor versions, because the old payment gem capped i18n; nothing failed, and only this diff showed it. For each unintended change: pin the gem back, or accept it explicitly with its own verification.

## Step 5: Re-run the bump until it resolves

Each resolved conflict can surface the next one. Repeat Steps 3 and 4 until `bundle install` succeeds, then proceed to Workflow 05 (`workflows/05-boot-smoke-test-workflow.md`).
