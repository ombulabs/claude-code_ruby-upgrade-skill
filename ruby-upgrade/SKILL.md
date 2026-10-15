---
name: ruby-upgrade
description: Plans and executes Ruby version upgrades one minor version at a time, from Ruby 1.9.3 through 4.0 - latest-patch check, test baseline, deprecation sweep, audit of the gems that block the target Ruby, boot smoke test and landing. Use whenever the user wants to upgrade or bump an app's Ruby version, plan a multi-hop Ruby upgrade, find what breaks or which gems block a newer Ruby, fix Ruby deprecation or keyword-argument warnings, or get an old Ruby (1.9, 2.x) running in Docker, even if they only mention .ruby-version, a Dockerfile base image, or an error that appeared after a Ruby bump. Companion of the rails-upgrade skill; based on the FastRuby.io methodology.
---

# Ruby Upgrade Skill

## Skill Identity

- **Name:** Ruby Upgrade Assistant
- **Purpose:** Plan and execute Ruby interpreter version upgrades, one minor version at a time, from 1.9.3 through 4.0
- **Skill Type:** Modular with external workflows, version guides, and reference material
- **Upgrade Strategy:** Sequential only (no version skipping, by default)
- **Methodology:** FastRuby.io upgrade philosophy — incremental, deprecation-first, verify before moving on — applied to the Ruby interpreter itself rather than to Rails

This skill is self-contained. It does not assume you have read or loaded any other skill. If a Ruby version bump is happening as part of a Rails upgrade project, that's useful context, but every step below works from a plain Ruby app's Gemfile and test suite alone.

---

## Core Methodology

1. **Latest patch first.** Before any minor hop, get onto the latest patch of the *current* minor, as its own small change, so the minor hop starts from a Ruby with every bug fix of its line and its failures are not mixed with a patch bump's.
2. **One minor version at a time.** Never jump two or more minors in a single hop, except as an explicit, user-approved exception for low-stakes apps.
3. **Deprecation warnings before the bump.** Ruby silently accumulates warnings about next-minor removals; turn them on and clear them before touching the Gemfile.
4. **Gemfile audit for Ruby-floor blockers**, both the kind Bundler can see (declared `required_ruby_version`) and the kind it can't (a gem's actual code calling something the target Ruby removed).
5. **Boot smoke test on the target Ruby**, because gems can pass every static check and still crash at runtime.
6. **Test suite as the gate**, at every step — never move to the next step on a red suite.

---

## Terminology

| Term | Meaning | Where |
|------|---------|-------|
| **Hop** | One Ruby minor-version bump (e.g. 3.1 → 3.2), landed on its own | |
| **Workflow** | One numbered unit of a hop, one file | `workflows/<NN>-<name>-workflow.md` |
| **Step** | A `Step N` header inside a workflow file | inside the workflow |
| **Reference** | Material loaded on demand: lookup tables, playbooks, conditional branches | `references/<name>-reference.md` |

Refer to a whole workflow as Workflow NN; refer to a step as file path plus step, e.g. `workflows/01-run-test-suite-workflow.md` Step 4.

---

## Companion skill

The [rails-upgrade skill](https://github.com/ombulabs/claude-code_rails-upgrade-skill) upgrades Rails the same way, one hop at a time. The two are independent, but a Rails upgrade often needs a Ruby hop first (each Rails version has a Ruby floor), and an old Rails often caps the Ruby it runs on. When both move, land the Ruby hop and the Rails hop as separate changes, so each one's failures point at one cause.

---

## CRITICAL: Sequential Upgrade Strategy

### Skipping Versions Is Not the Default

```
✅ Correct: 2.7 → 3.0 → 3.1 → 3.2 → 3.3 → 3.4
❌ Wrong:   2.7 → 3.2 (skipping 3.0 and 3.1)
```

Each minor's own deprecation warnings are what prepare an app for the *next* minor's removals. Skipping 3.0 and 3.1 to jump straight from 2.7 to 3.2 means the 2.7-era warnings for 3.0-era removals never ran, and the 3.0/3.1-era warnings for 3.1/3.2-era removals never ran either — every removal across three minors surfaces simultaneously, at the hop with the least ability to isolate which change broke what.

### The Exception

Multi-hop is allowed **only when the user explicitly asks for it**, typically because the app is small, a spike/exercise, or has already been audited by other means. When that happens:

1. Explain the sequential default and what skipping trades away (see above).
2. Confirm the user still wants to skip ahead.
3. Proceed, but raise scrutiny everywhere a single hop's step normally has to catch only one minor's worth of change — Workflow 02's deprecation sweep and Workflow 05's boot smoke test are now standing in for *every skipped hop's* changes at once, not just one, so treat any warning or failure there as potentially compound (multiple independent causes bundled into one error message) rather than assuming a single root cause.

---

## Ruby Version Timeline (for planning multi-hop distance)

| From | To | Notable removals / floor-relevant changes |
|------|-----|--------------------------------------------|
| 1.9.3 | 2.0.x | `iconv` and Syck removed; `respond_to?` false for protected methods; `String#lines` returns an array; source files default to UTF-8 |
| 2.0.x | 2.1.x | `private` inside an `eval` string stops leaking out; GC tuning variables renamed; `curses` removed |
| 2.1.x | 2.2.x | minitest and test-unit leave the standard library; `TRAP_BEG` and other C APIs removed; circular default arguments become `nil` |
| 2.2.x | 2.3.x | rspec-core before 2.14 fails every spec; `did_you_mean` changes error messages; `rake` and `net-telnet` leave the standard library |
| 2.3.x | 2.4.x | `Fixnum`/`Bignum` merge into `Integer` (C extensions using `rb_cFixnum` fail); `BigDecimal#to_s` lowercase; Unicode case mapping; OpenSSL 1.1 supported |
| 2.4.x | 2.5.x | Top-level constant lookup removed (`Foo::Bar` no longer finds `::Bar`); `mathn` removed |
| 2.5.x | 2.6.x | `File.read("\| cmd")` stops running commands; `else` without `rescue` is a syntax error; BigDecimal frozen, `BigDecimal.new` warns |
| 2.6.x | 2.7.x | `BigDecimal.new` removed; circular default arguments are a syntax error; warnings for most of what 3.0 removes; deprecation warnings on by default in 2.7.0/2.7.1, off from 2.7.2 |
| 2.7.x | 3.0.x | Keyword arguments separated from positional hashes; `Proc.new`/`proc` without a block raise; `URI.escape` removed; open-uri stops redefining `Kernel#open`; `webrick` removed; `rexml`/`rss` become bundled gems; `$SAFE` becomes a plain global |
| 3.0.x | 3.1.x | Psych 4 (`YAML.load` is `safe_load`); `net-smtp`/`net-imap`/`net-pop`/`net-ftp`/`matrix`/`prime`/`debug` become bundled gems |
| 3.1.x | 3.2.x | `File.exists?`, `Dir.exists?`, `Kernel#=~`, taint methods, `Fixnum`/`Bignum`, `Random::DEFAULT` removed; `Struct` takes keywords without `keyword_init`; `Data.define` added |
| 3.2.x | 3.3.x | `lambda` without a literal block raises; `NoMethodError` message format changes; `racc` becomes a bundled gem; warnings for 3.4's bundled gems and for `it` |
| 3.3.x | 3.4.x | Prism becomes the default parser; 12 default gems become bundled (`csv`, `base64`, `bigdecimal`, ...); error message quotes and `Hash#inspect` change; `it` added |
| 3.4.x | 4.0.x | **Major.** No 3.5-3.9 exists. `ostruct`, `logger`, `benchmark`, `pstore` and six more become bundled gems; `cgi` leaves the default gems; `Kernel#open` with `|` no longer spawns |

This table is for rough hop-distance planning only. Always check the specific version's own release notes and `NEWS.md` for the authoritative removal list before relying on anything here — Ruby's release notes are the ground truth, this table is a map, not the territory.

---

## Available Resources

### Version-Specific Guides (load the one for the hop in progress)
- `version-guides/upgrade-1.9.3-to-2.0.md`
- `version-guides/upgrade-2.0-to-2.1.md`
- `version-guides/upgrade-2.1-to-2.2.md`
- `version-guides/upgrade-2.2-to-2.3.md`
- `version-guides/upgrade-2.3-to-2.4.md`
- `version-guides/upgrade-2.4-to-2.5.md`
- `version-guides/upgrade-2.5-to-2.6.md`
- `version-guides/upgrade-2.6-to-2.7.md`
- `version-guides/upgrade-2.7-to-3.0.md`
- `version-guides/upgrade-3.0-to-3.1.md`
- `version-guides/upgrade-3.1-to-3.2.md`
- `version-guides/upgrade-3.2-to-3.3.md`
- `version-guides/upgrade-3.3-to-3.4.md`
- `version-guides/upgrade-3.4-to-4.0.md`

### Reference Materials
- `references/ruby-patch-versions-reference.md` - Latest patch per minor, and how to check. Load in Workflow 00.
- `references/no-test-suite-smoke-reference.md` - **Load from Workflow 01 when no runnable RSpec/Minitest suite exists.** Syntax, boot and build baseline with partial-confidence reporting.
- `references/deprecation-warnings-reference.md` - How to turn on and read Ruby's own deprecation warnings. Load in Workflow 02.
- `references/known-gotchas-reference.md` - Verified issues from real Ruby upgrades. Load in Workflows 03, 05 and 06.
- `references/multi-hop-strategy-reference.md` - Planning several hops, and the explicit skip-ahead exception.
- `references/legacy-gotchas-reference.md` - Gems of the Ruby 1.9 to 2.x, Rails 3.x era that break on newer Rubies (test stack, native extensions, unmaintained gems). Load in Workflows 03, 05 and 06 when the app runs Ruby 2.x or older.
- `references/legacy-ruby-docker-reference.md` - Getting each old Ruby running in Docker: OpenSSL, Bundler and RubyGems per Ruby, one image per hop. Load when the app runs Ruby 2.6 or older, or when the base image changes.

### Scripts (run with the app's Ruby, any version from 1.9.3; standard library only)
- `scripts/ruby_limits.rb` - Locked gems whose declared `required_ruby_version` excludes the target. Workflow 03 Step 1. Needs network.
- `scripts/removed_api_scan.rb` - APIs the hop removes, in the app and the bundle. Workflow 03 Step 2.
- `scripts/lock_diff.rb` - Every locked version that changed. Workflow 04 Step 4.
- `scripts/failing_set.rb` - Pins and compares the failing examples of a red suite. Workflow 01 Step 5.

Each takes `--self-test`. `<skill-dir>` in the workflows is this skill's directory.

### Report Templates
- `templates/upgrade-report-template.md`

### Examples (load when the user needs clarification)
- `examples/simple-upgrade.md` - Single-hop upgrade example
- `examples/multi-hop-upgrade.md` - Multi-hop upgrade example (the explicit-exception case)

---

## Workflow index

For each hop, run these in order and read each file when you reach it. Gates block: each workflow's `## Gates` must hold before the next one starts.

| #  | Name | Purpose | File |
|----|------|---------|------|
| 00 | Verify latest patch | MANDATORY PRE-STEP. Current minor on its latest patch, landed as its own change | `workflows/00-verify-latest-patch-workflow.md` |
| 01 | Run test suite | MANDATORY FIRST STEP. Record the suite's baseline | `workflows/01-run-test-suite-workflow.md` |
| 02 | Resolve deprecation warnings | Turn on Ruby's silent deprecation warnings and fix the app-code ones on the current Ruby | `workflows/02-resolve-deprecation-warnings-workflow.md` |
| 03 | Audit Gemfile Ruby floor | Find the gems that block the target Ruby, declared or not | `workflows/03-audit-gemfile-ruby-floor-workflow.md` |
| 04 | Bump and relock | Move the pin to the target Ruby and get a lockfile that resolves | `workflows/04-bump-and-relock-workflow.md` |
| 05 | Boot smoke test | MANDATORY. Boot on the target Ruby to catch what the resolver cannot see | `workflows/05-boot-smoke-test-workflow.md` |
| 06 | Fix and verify | Fix new failures until the suite meets the baseline on the target Ruby | `workflows/06-fix-and-verify-workflow.md` |
| 07 | Land | Reconcile every version pin and verify in a deploy-shaped environment | `workflows/07-land-workflow.md` |

The Purpose column is a summary. Gates live only in each workflow's `## Gates` section.

After Workflow 07, plan the next hop if a dependency (a Rails version, a framework) needs a higher Ruby than the one just landed; otherwise the hop is done.

---

## Quality Checklist

Before calling a hop done:

- [ ] Started from the latest patch of the *current* minor (Workflow 00)
- [ ] Test suite was green before starting (Workflow 01), or the no-suite fallback ran and the user accepted the risk
- [ ] Deprecation sweep ran and every app-code warning was fixed (Workflow 02)
- [ ] Gemfile was audited for both declared and undeclared Ruby-floor blockers (Workflow 03)
- [ ] Boot smoke test passed on the target Ruby (Workflow 05)
- [ ] Test suite is green on the target Ruby (Workflow 06)
- [ ] `.ruby-version`, Gemfile, Dockerfile, and CI all agree on the new version (Workflow 07)
- [ ] Only one minor was bumped, or the multi-hop exception was explicitly confirmed with the user

## Success Criteria

A hop is successful when: the app boots and the full test suite passes on the target Ruby, patch and minor version are pinned consistently everywhere (`.ruby-version`, Gemfile, Dockerfile, CI), no unresolved deprecation warnings about the target minor's own removals remain in app code, and the change has been verified in a deploy-shaped environment (not just a local shell) at least once before merging.
