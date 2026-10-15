# Ruby 2.6 → 2.7 Upgrade Guide

**Sources:** [NEWS for 2.7.0](https://github.com/ruby/ruby/blob/v2_7_0/NEWS); behavior checked in the official `ruby:2.6`, `ruby:2.7`, `ruby:2.7.0`, `ruby:2.7.1` and `ruby:2.7.2` Docker images.

---

## Overview

2.7 is the warning release for 3.0, and it also breaks a few things on its own.
- **`BigDecimal.new` is gone** (bigdecimal 2.0) and **a circular default argument is a syntax error**: both fail at load time, often inside gems.
- **Deprecation warnings** for everything 3.0 removes: printed by default on 2.7.0 and 2.7.1, silent from 2.7.2 unless `-W:deprecated` is set.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### `BigDecimal.new` Removed

**What Changed:**
Ruby 2.7 ships bigdecimal 2.0, where `BigDecimal.new` raises `NoMethodError: undefined method 'new' for BigDecimal:Class`. 2.6 warned on every call (`BigDecimal.new is deprecated; use BigDecimal() method instead`); 2.5 warned only with `-w`.

**Detection:**
```bash
grep -rn "BigDecimal\.new" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# BEFORE
BigDecimal.new(value.to_s)

# AFTER: works on 2.6 too, so it can land before the hop
BigDecimal(value.to_s)
```
Callers inside gems or an old framework need a newer release, or a shim defining `BigDecimal.new` until they move. Add a spec for each app caller on 2.6 before changing it.

#### Circular Default Arguments Are a Syntax Error

**What Changed:**
`def m(count = count)` no longer parses: `circular argument reference - count`. From 2.2 to 2.6 it parsed, with a warning, and the default was `nil` (before 2.2 it called the method `count`). The file fails when it is loaded, so an autoloaded file in a gem fails only when something first touches it.

**Detection:**
```bash
ruby -c path/to/file.rb
grep -rnE "def [a-z_]+\(.*\b([a-z_]+) *= *\1\b" app lib $(bundle show --paths)
```

**Fix:**
```ruby
# BEFORE
def declension(singular, plural, count = count)

# AFTER: what it meant before 2.2
def declension(singular, plural, count = self.count)
```
For a gem, move to a release without it; `references/legacy-gotchas-reference.md` names one (capybara 2.0.x).

### 🟡 MEDIUM PRIORITY

#### Deprecation Warnings for 3.0

**What Changed:**
2.7 warns about everything 3.0 removes or changes: keyword arguments passed as a hash, `Proc.new`/`proc` without a block, `$SAFE`, `URI.escape`, `Kernel#open` on a URL through open-uri. On 2.7.0 and 2.7.1 these print by default; from 2.7.2 on, `Warning[:deprecated]` is `false` and nothing prints without `-W:deprecated`.

**Detection:** run the suite with `RUBYOPT="-W:deprecated"` (`references/deprecation-warnings-reference.md`).

**Fix:** this is the next hop's Workflow 02: collect them now, fix them on 2.7 before bumping to 3.0. See `version-guides/upgrade-2.7-to-3.0.md`.

#### Libraries Removed From the Bundled Gems

**What Changed:**
`cmath`, `scanf`, `shell`, `sync`, `thwait` and `e2mmap` are no longer installed with Ruby: `cannot load such file -- scanf`.

**Detection:**
```bash
grep -rnE "require ['\"](cmath|scanf|shell|sync|thwait|e2mmap)['\"]" app lib config $(bundle show --paths)
```

**Fix:** add the gem of the same name to the Gemfile.

### 🟢 LOW PRIORITY

#### Taint Methods Do Nothing

**What Changed:**
`taint`, `untaint`, `trust` and `untrust` have no effect (every object is untainted), and setting `$SAFE` warns. They are removed in 3.2.

#### Non-Symbol Keys Accepted as Keyword Arguments

**What Changed:**
`def m(**opts)` accepts `m("a" => 1)`; 2.1 to 2.6 raised `ArgumentError`.

#### Pattern Matching (Experimental)

**What Changed:**
`case/in` exists, and warns `Pattern matching is experimental` on every use until 3.0.

#### Bundler 2.1 Ships With Ruby

**What Changed:**
Ruby 2.7 ships Bundler 2.1.4 and RubyGems 3.1. An app locked with Bundler 1.x keeps working with 1.17.3; see `references/legacy-ruby-docker-reference.md` for the releases each Ruby can run.

---

## What to Check Before Bumping

1. Replace `BigDecimal.new` on 2.6, with specs for each caller.
2. Run `ruby -c` over the app, and grep the bundle for circular default arguments.
3. Plan the 3.0 sweep: on 2.7.2 and later, warnings need `-W:deprecated`.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `NoMethodError: undefined method 'new' for BigDecimal:Class` | "`BigDecimal.new` Removed": `BigDecimal()` |
| `SyntaxError: circular argument reference - count` | "Circular Default Arguments Are a Syntax Error": `self.count` |
| No deprecation warnings at all on 2.7.2+ | "Deprecation Warnings for 3.0": `RUBYOPT="-W:deprecated"` |
| `LoadError: cannot load such file -- scanf` (or `cmath`, `shell`, `sync`, ...) | "Libraries Removed From the Bundled Gems": add the gem |
