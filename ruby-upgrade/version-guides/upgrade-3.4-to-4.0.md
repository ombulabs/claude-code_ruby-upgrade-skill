# Ruby 3.4 → 4.0 Upgrade Guide

**Sources:** [NEWS for 4.0.0](https://github.com/ruby/ruby/blob/v4.0.0/NEWS.md); behavior checked in the official `ruby:3.4` and `ruby:4.0` Docker images.

---

## Overview

A major version, but there is no 3.5 to 3.9: 4.0 is the next hop after 3.4, not a skip. For a typical app the surface is smaller than "major" suggests.
- **Ten default gems become bundled gems**, `ostruct` and `logger` among them: the main boot breaker.
- **`cgi` leaves the default gems**, except its escape methods.
- **Process creation through a leading `|`** is removed.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### Ten Default Gems Become Bundled Gems

**What Changed:**
`ostruct`, `logger`, `benchmark`, `pstore`, `rdoc`, `win32ole`, `irb`, `reline`, `readline` and `fiddle` are installed with Ruby but, under Bundler, load only if the Gemfile or a gemspec lists them: `LoadError: cannot load such file -- ostruct`. The requirer is often a gem loaded during boot, not app code, so the app fails to boot rather than at one call site. For example, Active Support 7.1.4 requires `logger` and `benchmark` without declaring them; 8.0.0 declares both.

**Detection:**
The 3.4 sweep under Bundler warns about each of them except the `readline` wrapper: `ostruct was loaded from the standard library, but will no longer be part of the default gems starting from Ruby 4.0.0`. In a Rails app the warning's location is often zeitwerk's `kernel.rb`: zeitwerk wraps `Kernel#require`, so it appears in the stack of later requires, but it does not use `ostruct` itself. Find the real requirer with:
```bash
grep -rlnE "require ['\"](ostruct|logger|benchmark|pstore)['\"]" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile: every gem the 3.4 sweep named
gem "ostruct"
gem "logger"
gem "benchmark"
```
Harmless on 3.4 and required on 4.0, so add them unconditionally, before the bump. When the consumer is a gem, the fix is a Gemfile entry, not a `require` in the app (see `references/known-gotchas-reference.md`, "Default/bundled gems that stop being implicitly available").

### 🟡 MEDIUM PRIORITY

#### `cgi` Leaves the Default Gems

**What Changed:**
Only `cgi/escape` remains: `CGI.escape`, `CGI.escapeHTML`, `CGI.escapeURIComponent`, `CGI.escapeElement` and their unescape pairs. `require "cgi"` still succeeds but loads only those, so `CGI::Cookie`, `CGI::Util` and the rest raise `NameError`.

**Detection:**
```bash
grep -rnE "CGI::(Cookie|Util|Session)|CGI\.new\b" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile, if the app or a gem uses more than the escape methods
gem "cgi"
```

#### Process Creation Through a Leading `|` Removed

**What Changed:**
`Kernel#open`, `URI.open` and the `IO` class methods (`IO.read`, `IO.readlines`, `IO.foreach`, `IO.write`, `IO.binread`) no longer start a process for a string starting with `|`; they treat it as a file name and raise `Errno::ENOENT`. 3.3 and 3.4 warned.

**Detection:**
```bash
grep -rnE "(open|read|readlines|foreach|write|binread)\(['\"]\|" app lib config
```

**Fix:**
```ruby
# BEFORE
IO.read("|git rev-parse HEAD")

# AFTER
IO.popen(["git", "rev-parse", "HEAD"], &:read)
```

#### `Net::HTTP` No Longer Sets a Default `Content-Type`

**What Changed:**
A request with a body (`POST`, `PUT`) and no `Content-Type` header used to be sent as `application/x-www-form-urlencoded`. It is now sent without the header, which some servers reject.

**Detection:**
```bash
grep -rnE "Net::HTTP::(Post|Put|Patch)\.new|\.post\(|\.request_post" app lib
```
Read each hit for a missing `Content-Type`.

**Fix:** set the header explicitly, or use `set_form_data`, which sets it.

### 🟢 LOW PRIORITY

#### `SortedSet` Removed

**What Changed:**
`Set` moves into core, and `set/sorted_set.rb` is gone: `SortedSet` raises `NameError`.

**Fix:** add the `sorted_set` gem and `require "sorted_set"`.

#### Bundler That Ships With 4.0

**What Changed:**
Ruby 4.0 ships a Bundler on the 4.0 line. If the lock pinned a *higher* Bundler patch than the one the new Ruby ships, a plain relock quietly writes the lower version into `BUNDLED WITH`: a downgrade hiding in the Ruby-hop diff.

**Fix:** check the direction after relocking and restore the higher pin with `bundle update --bundler=<version>` (see `workflows/07-land-workflow.md` Step 4).

#### Other Removals and Changes

**What Changed:**
`Process::Status#&` and `#>>` are removed; `ObjectSpace._id2ref` is deprecated; `Ractor.yield`, `Ractor#take` and the `close_incoming`/`close_outgoing` methods are replaced by `Ractor::Port`; `*nil` no longer calls `nil.to_a`. Backtraces no longer show `<internal:...>` frames, and "wrong number of arguments" backtraces include the receiver's class.

---

## What to Check Before Bumping

1. Run the deprecation sweep on 3.4 under Bundler: the warnings for the nine warned gems show up there.
2. Add every flagged gem (`ostruct`, `logger`, `benchmark`, ...) to the Gemfile before the boot smoke test, or boot fails.
3. Grep for `CGI::` beyond the escape methods and for `|` process opens.
4. Boot on 4.0 (Workflow 05) before trusting the suite: a framework `require` that breaks stops everything.
5. Re-check the `BUNDLED WITH` direction after relocking.
6. Confirm the analyzers know 4.0: an old RuboCop, standard or RBS tool aborts on an unknown Ruby (see `references/known-gotchas-reference.md`).

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `LoadError: cannot load such file -- ostruct` (or `logger`, `benchmark`, `pstore`, ...) | "Ten Default Gems Become Bundled Gems": add the gem |
| `NameError: uninitialized constant CGI::Cookie` (or `CGI::Util`) | "`cgi` Leaves the Default Gems": add the `cgi` gem |
| `Errno::ENOENT` for a file name starting with `\|` | "Process Creation Through a Leading `\|` Removed": `IO.popen` |
| A server rejects a `POST` that worked on 3.4 | "`Net::HTTP` No Longer Sets a Default `Content-Type`": set the header |
| `NameError: uninitialized constant SortedSet` | "`SortedSet` Removed": add the `sorted_set` gem |
| `BUNDLED WITH` moved to a lower version in the diff | "Bundler That Ships With 4.0": `bundle update --bundler` |
