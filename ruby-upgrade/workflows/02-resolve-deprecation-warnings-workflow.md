# Workflow 02: Resolve Deprecation Warnings

**Purpose:** Surface everything the *current* Ruby already warns about regarding the *next* minor's removals, and fix the app-code half of it, before touching the Gemfile's `ruby` directive.

**When to use:** After Workflow 01's baseline, on the latest patch of the current minor (Workflow 00).

## Inputs

- Workflow 01's test command and baseline

## Outputs

- Deduplicated warning list, triaged into app code, gem code and tooling
- Sweep result for the upgrade report

## Gates (must be true before the next workflow that runs)

- Every app-code warning from the sweep is fixed, and the suite still meets the baseline.

## Step 1: Check for Silenced Warnings

```bash
grep -rnE "\\\$VERBOSE\s*=\s*nil|Warning\[:deprecated\]\s*=\s*false|Warning\.filters|-W0\b" \
  . --include="*.rb" --include="Rakefile" --include=".rspec" 2>/dev/null
```

If found, understand why before removing — see `references/deprecation-warnings-reference.md` for common culprits and how to scope a fix narrowly instead of removing a silencer wholesale.

## Step 2: Run the Suite With Warnings Enabled

```bash
RUBYOPT="-W:deprecated" bundle exec rspec 2>&1 >/dev/null | grep "warning:" | sort -u
```

Substitute the app's actual test command (`bin/rails test`, `bundle exec rake test`, etc.). Full technique, including narrower single-file scoping, is in `references/deprecation-warnings-reference.md`.

## Step 3: Triage Every Warning

Split into three buckets by file path:

- **App code** (`app/`, `lib/`, `config/`) — fix now, this hop.
- **Gem code** (the gem install path / `vendor/bundle`) — check for a newer gem release or maintained fork (see `references/known-gotchas-reference.md` for confirmed real examples of this exact situation); if none exists and it's not yet breaking, defer to the next hop.
- **Tooling / bundler itself** (paths under bundler's own install, e.g. `.../gems/bundler-X.Y.Z/lib/bundler/vendor/...`) — not app code and not one of *your* gems, so it belongs in neither bucket above. An outdated bundler is its own source of Ruby-deprecation noise. Confirmed real example (Ruby 3.2 → 3.3): bundler `2.2.21`'s vendored Thor triggered `warning: constant DidYouMean::SPELL_CHECKERS is deprecated` on every command. The fix is to move to the bundler shipped with (or supported by) the target Ruby — which usually happens for free when you relock on the target Ruby: `bundle lock` / `bundle install` rewrites `BUNDLED WITH` to the newer bundler and the warning disappears. Don't chase these as if they were app or app-gem issues.

## Step 4: Fix Every App-Code Warning

Apply the fix, re-run Step 2's command, confirm the warning is gone. Repeat until the app-code bucket is empty.

## Step 5: Re-run the Full Test Suite

Confirm the fixes didn't break anything, using the same command as `workflows/01-run-test-suite-workflow.md` Step 3.

## Step 6: Record the Sweep Result

Use the output format in `references/deprecation-warnings-reference.md` — this becomes part of the upgrade report (`templates/upgrade-report-template.md`).

---

## A clean sweep is a result

A completely clean sweep is a real, reportable result — say so explicitly rather than treating "nothing to fix" as "nothing was checked."
