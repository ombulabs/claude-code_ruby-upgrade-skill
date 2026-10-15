# Ruby 2.4 → 2.5 Upgrade Guide

**Sources:** [NEWS for 2.5.0](https://github.com/ruby/ruby/blob/v2_5_0/NEWS); behavior checked in the official `ruby:2.4` and `ruby:2.5` Docker images.

---

## Overview

- **Top-level constant lookup is removed:** `Foo::Bar` no longer falls back to a top-level `Bar`. In a Rails app with namespaced models this is the change that breaks.
- **`mathn` is removed**, and `Logger.new("| cmd")` stops running the command.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### Top-Level Constant Lookup Removed

**What Changed:**
When `Foo` has no `Bar`, `Foo::Bar` used to return the top-level `Bar` with the warning `toplevel constant Bar referenced by Foo::Bar`. 2.5 raises `NameError: uninitialized constant Foo::Bar`. Apps hit it through namespaced classes that relied on the fallback (`Admin::User` meaning `::User`).

**Detection:**
Run the suite on 2.4 with warnings and collect `toplevel constant ... referenced by ...`:
```bash
RUBYOPT=-w bundle exec rspec 2>&1 | grep "toplevel constant" | sort -u
```

**Fix:**
```ruby
# BEFORE: worked on 2.4 with a warning when Admin::User does not exist
Admin::User.find(id)

# AFTER: say which constant is meant
::User.find(id)
```

### 🟡 MEDIUM PRIORITY

#### `mathn` Removed

**What Changed:**
`require "mathn"` raises `LoadError: cannot load such file -- mathn`. 2.2 to 2.4 warned on load (`lib/mathn.rb is deprecated`). `mathn` changed integer division globally (`1/2` became `(1/2)`), so code written under it may depend on rational results.

**Detection:**
```bash
grep -rn "mathn" app lib config $(bundle show --paths)
```

**Fix:** remove the require and use `Rational` explicitly where a rational result is needed (`Rational(1, 2)`, `1r / 2`). The `mathn` gem exists for code that cannot change yet.

#### `Logger.new` With a Pipe No Longer Runs a Command

**What Changed:**
A string argument is only a file name: `Logger.new("| tee log")` raises `Errno::ENOENT`. Before 2.5 it opened a pipe to the command.

**Detection:**
```bash
grep -rnE "Logger\.new\(['\"]\|" app lib config
```

**Fix:** pass an IO: `Logger.new(IO.popen(["tee", "log"], "w"))`.

### 🟢 LOW PRIORITY

#### `Random.raw_seed` Renamed

**What Changed:**
`Random.raw_seed` raises `NoMethodError`; it is now `Random.urandom`.

#### Many Libraries Become Default Gems

**What Changed:**
`csv`, `date`, `fileutils`, `stringio`, `webrick`, `zlib` and others become default gems. Nothing changes under Bundler.

#### `rescue` Inside `do`/`end` Blocks (Additive)

**What Changed:**
A `do ... end` block can have `rescue`, `else` and `ensure` without a `begin`.

---

## What to Check Before Bumping

1. Run the suite on 2.4 with `-w` and collect every `toplevel constant ... referenced by` warning; each one is a `NameError` on 2.5.
2. Grep the app and the bundle for `mathn`.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `NameError: uninitialized constant Foo::Bar` where `Bar` exists at the top level | "Top-Level Constant Lookup Removed": `::Bar` |
| `LoadError: cannot load such file -- mathn` | "`mathn` Removed": use `Rational` |
| `Errno::ENOENT` from `Logger.new` | "`Logger.new` With a Pipe No Longer Runs a Command": pass an IO |
| `NoMethodError: undefined method 'raw_seed' for Random:Class` | "`Random.raw_seed` Renamed": `Random.urandom` |
