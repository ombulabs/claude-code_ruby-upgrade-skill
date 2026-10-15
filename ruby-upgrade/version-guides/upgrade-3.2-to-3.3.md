# Ruby 3.2 → 3.3 Upgrade Guide

**Sources:** [NEWS for 3.3.0](https://github.com/ruby/ruby/blob/v3_3_0/NEWS.md); behavior checked in the official `ruby:3.2` and `ruby:3.3` Docker images.

---

## Overview

A light hop for app code; its main job is preparing 3.4.
- **Test suites** fail on exact `NoMethodError` messages, which change format.
- **`lambda` without a literal block** raises after warning since 3.0.
- **Warnings for 3.4's twelve bundled gems** appear, but only under Bundler 2.5 or later: relock on 3.3 before the sweep.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

None for most apps. Check the MEDIUM entries; gems with native extensions still need a release built for 3.3, which the boot smoke test (Workflow 05) catches.

### 🟡 MEDIUM PRIORITY

#### `NoMethodError` Messages Change Format

**What Changed:**
The message no longer calls `#inspect` on the receiver. ``undefined method `foo' for nil:NilClass`` becomes ``undefined method `foo' for nil``, and other receivers read ``for an instance of ClassName``. Tests that assert on the exact message fail.

**Detection:**
```bash
grep -rnE "for nil:NilClass|undefined method .* for #<" spec test
```

**Fix:**
```ruby
# BEFORE
expect { call }.to raise_error(NoMethodError, "undefined method `name' for nil:NilClass")

# AFTER: match the stable part
expect { call }.to raise_error(NoMethodError, /undefined method .name. for nil/)
```
The quotes change again in 3.4 (backtick to single quote), so a pattern that accepts either saves a second edit.

#### `lambda` Without a Literal Block Raises

**What Changed:**
`lambda(&some_proc)` raises `ArgumentError: the lambda method requires a literal block`. It returned the proc unchanged, with a warning under `-W:deprecated`, since 3.0.

**Detection:** the deprecation sweep on 3.2 (`lambda without a literal block is deprecated`) names each call site.

**Fix:**
```ruby
# BEFORE
handler = lambda(&block)

# AFTER: the block is already a proc
handler = block
```

#### `racc` Becomes a Bundled Gem

**What Changed:**
Under Bundler, `racc` loads only if the Gemfile or a gemspec lists it. Parsers generated with racc need its runtime (`racc/parser`), so a gem that ships one without declaring `racc` fails to load.

**Detection:**
```bash
grep -rn "racc/parser" app lib $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile
gem "racc"
```

#### Warnings for 3.4's Bundled Gems Need Bundler 2.5

**What Changed:**
Ruby 3.3 warns when code requires one of the twelve default gems that become bundled in 3.4 (`csv`, `base64`, `bigdecimal`, `mutex_m`, `observer`, `abbrev`, `getoptlong`, `drb`, `nkf`, `syslog`, `resolv-replace`, `rinda`) without it being in the Gemfile: `csv was loaded from the standard library, but will no longer be part of the default gems starting from Ruby 3.4.0`. The check lives in Bundler: it runs under `bundle exec` with Bundler 2.5 or later and prints without `-W:deprecated`. With Bundler 2.4 (checked with 2.4.22), or outside Bundler, nothing is printed.

**Detection:** relock on 3.3 so `BUNDLED WITH` moves to the 2.5 line it ships, then run the suite and boot under `bundle exec` and collect the warnings.

**Fix:** add each gem the warnings name to the Gemfile in this hop; they are harmless on 3.3 and required on 3.4.

### 🟢 LOW PRIORITY

#### `it` Without Arguments Warns

**What Changed:**
`it` is not a block parameter yet. 3.3 warns when a block with no parameters calls a method named `it` with no arguments and no block (`` `it` calls without arguments will refer to the first block param in Ruby 3.4 ``), because 3.4 makes `it` the block's first parameter. RSpec's `it` passes a description or a block, so specs do not warn.

#### Process Creation With a Leading `|` Warns

**What Changed:**
`Kernel#open`, `URI.open`, `IO.read`, `IO.readlines`, `IO.foreach`, `IO.write` and `IO.binread` with a string starting with `|` still run the command but warn (`Calling Kernel#open with a leading '|' is deprecated and will be removed in Ruby 4.0`). 4.0 removes it.

**Fix:** `IO.popen(["cmd", "arg"]).read`.

#### `ext/readline` Retired

**What Changed:**
`readline` is provided by `reline`. Add the `readline-ext` gem only if something needs the C extension.

#### Anonymous Parameters Cannot Be Forwarded From Inside a Block

**What Changed:**
A method with anonymous `*`, `**` or `&` parameters that forwards them from inside a block that also takes anonymous parameters is a `SyntaxError` (`anonymous rest parameter is also used within block`).

#### Prism Ships as a Default Gem

**What Changed:**
`require "prism"` gives the new parser's API; `--parser=prism` exists for debugging only. The default parser switches in 3.4. Tools that parse Ruby source (linters, code generators) should get a release that knows 3.3.

#### YJIT Improvements

**What Changed:**
YJIT is faster and uses less memory. Enabling it (`RUBY_YJIT_ENABLE=1`) is a separate change from the hop: land the version bump first, so a regression points at one cause.

---

## What to Check Before Bumping

1. Run the deprecation sweep on 3.2: `lambda` without a literal block warned there.
2. Grep the suite for exact `NoMethodError` message assertions.
3. After relocking on 3.3, run the suite under `bundle exec` and collect the bundled-gem warnings for 3.4.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| An expected `for nil:NilClass` message now reads `for nil` (or `for an instance of Foo`) | "`NoMethodError` Messages Change Format": match the stable part |
| `ArgumentError: the lambda method requires a literal block` | "`lambda` Without a Literal Block Raises": use the proc |
| `cannot load such file -- racc/parser` | "`racc` Becomes a Bundled Gem": add the gem |
| `warning: csv was loaded from the standard library, but will no longer be part of the default gems starting from Ruby 3.4.0` | "Warnings for 3.4's Bundled Gems Need Bundler 2.5": add the gem |
| `` warning: `it` calls without arguments will refer to the first block param in Ruby 3.4 `` | "`it` Without Arguments Warns": rename the method or call `it()` |
| `warning: Calling Kernel#open with a leading '\|' is deprecated` | "Process Creation With a Leading `\|` Warns": `IO.popen` |
