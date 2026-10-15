# Workflow 04: Bump and Relock

**Purpose:** Move the app to the target Ruby and get a lockfile that resolves on it, so Workflow 05 can boot it.

**When to use:** After Workflow 03's audit, once every known blocker has a planned resolution.

## Inputs

- Workflow 03's blocker list
- The target version: the latest patch of the next minor (`references/ruby-patch-versions-reference.md`)

## Outputs

- `Gemfile` / `.ruby-version` (and the image, if the app runs in Docker) on the target Ruby
- A `Gemfile.lock` that resolves on the target Ruby

## Gates (must be true before the next workflow that runs)

- `bundle install` succeeds on the target Ruby.

## Step 1: Bump the pin

```ruby
# Gemfile
ruby "3.0.7"  # was "2.7.8": one minor at a time, latest patch of the target minor
```

Bump `.ruby-version` (and the `Dockerfile` base image, if any) to the same version. The remaining pins (CI, `.tool-versions`) are reconciled in Workflow 07.

## Step 2: Relock on the target Ruby

```bash
bundle lock
bundle install
```

If `bundle lock` reports a conflict, it names the blocking gem and its requirement directly: resolve it as Workflow 03 Step 4 describes, then retry.

## Step 3: Re-run the bump until it resolves

Each resolved conflict can surface the next one. Repeat Step 2 until `bundle install` succeeds, then proceed to Workflow 05 (`workflows/05-boot-smoke-test-workflow.md`).
