# Ruby 2.1 → 2.2 Upgrade Guide

**Sources:** [NEWS for 2.2.0](https://github.com/ruby/ruby/blob/v2_2_0/NEWS); behavior checked in the official `ruby:2.1` and `ruby:2.2` Docker images.

---

## Overview

- **minitest and test-unit leave the standard library**: under Bundler, `require "test/unit"` fails, and the minitest Ruby offers is 5, not the 4 that old test helpers expect.
- **Deprecated C APIs are removed**, so old native extensions stop compiling.
- **A circular default argument** (`count = count`) silently changes meaning.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### minitest and test-unit Leave the Standard Library

**What Changed:**
Ruby 2.1 shipped minitest 4.7.5 and test-unit 2.1 inside the standard library; 2.2 ships them as bundled gems (minitest 5, test-unit 3). Under Bundler, without Gemfile entries, `require "test/unit"` and `require "minitest/unit"` raise `LoadError`. Test helpers of the Rails 3.2 era require `test/unit` and expect the minitest 4 API.

**Detection:**
```bash
grep -rnE "require ['\"](test/unit|minitest)" test spec config $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile
group :test do
  gem "minitest", "~> 4.7"
  gem "test-unit", ">= 3.0", "< 3.7.1"
end
```
The upper bound keeps the entry loadable on 1.9.3 and 2.0, where it should land first: from 3.7.1 test-unit's `lib/test-unit.rb` uses `__dir__` (see `references/legacy-gotchas-reference.md`).

#### Native Extensions Using Removed C APIs Fail to Compile

**What Changed:**
APIs deprecated since 1.9 are removed: `TRAP_BEG`/`TRAP_END`, `rb_thread_blocking_region`, `rb_thread_select`, `Check_SafeStr` and others (the full list is in the NEWS). Gems that still use them fail in `bundle install`: `error: 'TRAP_BEG' undeclared`.

**Detection:** `bundle install` on 2.2 names each failing gem. *Reproduced:* `mysql2` 0.3.12b5 fails, 0.3.21 builds; `eventmachine` 1.0.3 (pulled in by `thin`) fails on `rb_thread_select`, 1.0.4 builds.

**Fix:** bump each one to a release that builds; see `references/legacy-gotchas-reference.md`.

### 🟡 MEDIUM PRIORITY

#### Circular Default Arguments Mean the Parameter

**What Changed:**
In `def m(count = count)`, the `count` on the right used to call the method `count`; from 2.2 it is the parameter itself, so the default is `nil`, with the warning `circular argument reference - count`. *Reproduced:* the same code returns the method's value on 2.1 and `nil` on 2.2. It becomes a syntax error in 2.7.

**Detection:**
```bash
grep -rnE "def [a-z_]+\(.*\b([a-z_]+) *= *\1\b" app lib $(bundle show --paths)
```

**Fix:** `def m(count = self.count)`.

#### `Hash#reject` on a Subclass Returns a Plain `Hash`

**What Changed:**
`reject` on an instance of a `Hash` subclass returns a `Hash`, without the subclass, its instance variables or its default value. 2.1 warned about it.

**Fix:** call `dup.delete_if { }` where the subclass must survive.

#### `Digest::HMAC`, `DL` and the YAML Engine Switch Removed

**What Changed:**
`require "digest/hmac"` and `require "dl"` raise `LoadError` (2.1 warned `DL is deprecated, please use Fiddle`), and `YAML::ENGINE` (`Psych::EngineManager`) is gone.

**Fix:** `OpenSSL::HMAC`, `Fiddle`, and remove any `YAML::ENGINE.yamler` line.

### 🟢 LOW PRIORITY

#### `mathn` Warns on Load

**What Changed:**
`require "mathn"` warns `lib/mathn.rb is deprecated`; it is removed in 2.5.

#### `nil`, `true` and `false` Are Frozen

**What Changed:**
Defining singleton methods or instance variables on them raises.

#### Other Changes in the NEWS

**What Changed:**
`GC.stat` keys are renamed; `Time.parse`, `Time.strptime` and friends may return fixed-offset times, and `Time.strptime` raises without date information; `Math.log` raises for a negative base.

---

## What to Check Before Bumping

1. Add `minitest` and `test-unit` to the Gemfile if the suite or a test helper requires them.
2. Run `bundle install` on 2.2 and bump every native gem that fails.
3. Grep the app and the bundle for circular default arguments.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `LoadError: cannot load such file -- test/unit` | "minitest and test-unit Leave the Standard Library": add the gems |
| `error: 'TRAP_BEG' undeclared` while building a gem | "Native Extensions Using Removed C APIs Fail to Compile": bump the gem |
| `warning: circular argument reference` | "Circular Default Arguments Mean the Parameter": `self.count` |
| A `Hash` subclass loses its default after `reject` | "`Hash#reject` on a Subclass Returns a Plain `Hash`": `dup.delete_if` |
| `LoadError: cannot load such file -- digest/hmac` (or `dl`) | "`Digest::HMAC`, `DL` and the YAML Engine Switch Removed": `OpenSSL::HMAC` |
