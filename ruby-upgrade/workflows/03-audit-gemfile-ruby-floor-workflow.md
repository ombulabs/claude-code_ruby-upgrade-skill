# Workflow 03: Audit Gemfile Ruby Floor

**Purpose:** Find every gem that will block or silently misbehave on the target Ruby, before spending time on the bump itself.

**When to use:** After Workflow 02's sweep is clean.

## Inputs

- `Gemfile`, `Gemfile.lock`
- The target Ruby version

## Outputs

- Blocker list: gem, current version, required Ruby, resolution (bump / fork / replace / drop)

## Gates (must be true before the next workflow that runs)

- Every gem known to block the target Ruby has a planned resolution.

## Two Distinct Failure Modes

1. **Declared floor exceeds the target.** Cheap to check, and Bundler enforces it automatically at `bundle lock` time — you'll find out the moment you bump the Gemfile's `ruby` directive.
2. **Declared floor is honest, but the gem's actual code isn't.** It calls a Ruby API that was removed, or uses syntax only valid on a newer Ruby than it claims. Static checks and `bundle install` both say "compatible"; only running the code proves otherwise. This is what Workflow 05 (`workflows/05-boot-smoke-test-workflow.md`) exists to catch — this workflow's job is to catch what it *can* see cheaply and to flag known-risky gems for extra attention at the boot smoke test.
3. **The gem installs and runs fine, but refuses to *analyze* against the new Ruby.** Linters/analyzers (RuboCop and its plugins, `standard`, RBS/`steep` tooling) key off an internal Ruby-version table; a version released before your target Ruby existed rejects it as unknown (`RuboCop found unknown Ruby version: 3.4`) and aborts. Neither `bundle install`, the boot smoke test, nor the test suite catches this — only a CI **lint** step does, so it's a common "everything green locally, CI lint red" surprise. Fix: bump the analyzer(s) in the same hop (see `references/known-gotchas-reference.md`, "A pinned linter/analyzer rejects the new Ruby").

---

## Step 1: Check Every Gem's Declared Floor

```bash
ruby <skill-dir>/scripts/ruby_limits.rb --target 3.2.11 Gemfile.lock
```

`scripts/ruby_limits.rb` asks rubygems.org for the gemspec of every locked version and lists each one whose `required_ruby_version` excludes the target, all at once. Gems it cannot find there (git, path or private gems) are listed for a check by hand. It runs on the app's current Ruby, back to 1.9.3.

Without network access, the fastest real signal is just bumping the Gemfile's `ruby` directive and running `bundle lock` (Workflow 04) — if any gem's `required_ruby_version` conflicts, Bundler's resolver error names the exact gem and constraint. Running this check *before* the bump is only useful when you want a report ahead of actually attempting the change; otherwise, Workflow 04's `bundle lock` output is the audit.

## Step 2: Scan for APIs the Target Removes

```bash
ruby <skill-dir>/scripts/removed_api_scan.rb --to 3.2 --bundle
```

`scripts/removed_api_scan.rb` greps the app and every installed gem for APIs removed between the running Ruby and the target (`File.exists?`, `Fixnum`, `URI.escape`, `BigDecimal.new`, circular default arguments, ...), and names the guide entry with the fix for each. These are the gems that pass Step 1 and then fail at boot. Grep finds candidates: read each hit, and expect some in code that never runs.

## Step 3: Check `references/known-gotchas-reference.md` for Known-Risky Gems

Cross-reference the Gemfile against gems already known to have runtime-only (undeclared) Ruby-floor issues: `aws-sdk` v2 (`Proc.new`, removed in 3.0), old `paperclip` (`URI.escape`, removed in 3.0). If either is present, plan the swap (modern per-service SDK, `kt-paperclip` fork, after checking its own Rails floor) as part of this hop rather than discovering it at the boot smoke test. For an app on Ruby 2.x or older, also read `references/legacy-gotchas-reference.md`.

## Step 4: Check Gems With an Independent Ruby Floor of Their Own

Dev/test-only gems (spring, certain linters, certain debugging gems) sometimes have a Ruby floor *unrelated* to the app's own framework version. If any such gem was previously removed because it needed a newer Ruby than the app had at the time, check whether the target Ruby now clears that floor and whether re-adding it introduces a *new* requirement (see `references/known-gotchas-reference.md`'s spring example) — don't assume re-adding it is a no-op just because the original blocking reason is now resolved.

## Step 5: Read Each Blocking Gem's CHANGELOG

When `bundle lock` (Workflow 04) reports a conflict, it names the gem and the required version bump directly. For each:

1. Check if a newer release fixes the Ruby-floor issue — bump it.
2. If no fix exists, check for a maintained fork.
3. If neither, evaluate whether the gem can be dropped or replaced.

---

## Output

A short list, per blocking gem: current version, required Ruby, target Ruby, and the resolution (bump / fork / replace / drop). Feed this into `templates/upgrade-report-template.md`.
