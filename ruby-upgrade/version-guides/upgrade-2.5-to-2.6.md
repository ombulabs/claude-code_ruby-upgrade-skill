# Ruby 2.5 → 2.6 Upgrade Guide

**Sources:** [NEWS for 2.6.0](https://github.com/ruby/ruby/blob/v2_6_0/NEWS); behavior checked in the official `ruby:2.5` and `ruby:2.6` Docker images.

---

## Overview

A light hop for most apps.
- **`File.read("| cmd")`** and the other `File` readers stop running commands.
- **`else` without `rescue`** in a method body becomes a syntax error.
- **BigDecimal** values are frozen, and `BigDecimal.new` warns on every call ahead of its removal in 2.7.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

None for most apps. Gems with native extensions need a release built for 2.6, which the boot smoke test (Workflow 05) catches.

### 🟡 MEDIUM PRIORITY

#### `File` Readers No Longer Run Commands

**What Changed:**
`File.read`, `File.binread`, `File.write`, `File.binwrite`, `File.foreach` and `File.readlines` (and the matching `Pathname` methods) treat a path starting with `|` as a file name: `Errno::ENOENT (No such file or directory @ rb_sysopen - | echo hi)`. On 2.5 they ran the command. `IO.read` and `Kernel#open` still run it until 4.0.

**Detection:**
```bash
grep -rnE "(File|Pathname)\.?[a-z_]*\(['\"]\|" app lib config
```

**Fix:**
```ruby
# BEFORE
File.read("| git rev-parse HEAD")

# AFTER
IO.popen(["git", "rev-parse", "HEAD"], &:read)
```

#### `else` Without `rescue` Is a Syntax Error

**What Changed:**
An `else` clause in a method or `begin` body with no `rescue` stops parsing (`else without rescue is useless`). 2.5 only warned.

**Detection:**
```bash
ruby -wc path/to/file.rb
```
Run it over the app on 2.5: the warning names each line.

**Fix:** remove the `else` and keep its body after the main body, or add the `rescue` that was meant to be there.

#### BigDecimal Values Are Frozen; `BigDecimal.new` Warns

**What Changed:**
Every `BigDecimal` is frozen, so code that defines singleton methods or instance variables on one raises `FrozenError`. `BigDecimal.new` warns on every call, without `-w` (`BigDecimal.new is deprecated; use BigDecimal() method instead`), and is removed in 2.7. `BigDecimal.allocate` and `BigDecimal.ver` are removed.

**Detection:**
```bash
grep -rnE "BigDecimal\.(new|allocate|ver)\b" app lib config $(bundle show --paths)
```

**Fix:** `BigDecimal(value)` instead of `BigDecimal.new(value)`; it works on 2.5 as well, so it can land before the hop.

### 🟢 LOW PRIORITY

#### `Object#=~` Deprecated

**What Changed:**
`=~` on an object that is not a `String`, `Regexp` or `Symbol` warns under `-w` (`deprecated Object#=~ is called on Object; it always returns nil`). It is removed in 3.2.

#### Bundler Becomes a Default Gem

**What Changed:**
Ruby 2.6 ships Bundler 1.17.2 as a default gem, so a `bundle` command exists without `gem install bundler`. An image that installs another Bundler version should pin it, so the lockfile's `BUNDLED WITH` and the image agree (see `references/legacy-ruby-docker-reference.md`).

#### More Libraries Become Default Gems

**What Changed:**
`forwardable`, `logger`, `matrix`, `mutex_m`, `ostruct`, `prime`, `rexml`, `rss` and others become default gems. Nothing changes under Bundler.

#### Endless Ranges (Additive)

**What Changed:**
`ary[1..]` and `(1..)` are valid.

---

## What to Check Before Bumping

1. Run `ruby -wc` over the app on 2.5 and fix every `else without rescue` warning.
2. Replace `BigDecimal.new` with `BigDecimal()`; it is removed one hop later.
3. Grep for `File.read("|...")`-style command execution.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `Errno::ENOENT (No such file or directory @ rb_sysopen - \| ...)` | "`File` Readers No Longer Run Commands": `IO.popen` |
| `SyntaxError: else without rescue is useless` | "`else` Without `rescue` Is a Syntax Error": drop the `else` |
| `FrozenError: can't modify frozen BigDecimal` | "BigDecimal Values Are Frozen; `BigDecimal.new` Warns": don't mutate it |
| `warning: BigDecimal.new is deprecated` | "BigDecimal Values Are Frozen; `BigDecimal.new` Warns": `BigDecimal()` |
