# Ruby 2.7 → 3.0 Upgrade Guide

**Sources:** [NEWS for 3.0.0](https://github.com/ruby/ruby/blob/v3_0_0/NEWS.md); behavior checked in the official `ruby:2.7` and `ruby:3.0` Docker images.

---

## Overview

Ruby 3.0 is the payoff of 2.7's deprecation campaign: most of what breaks here warned on 2.7 under `-W:deprecated`.
- **Keyword arguments** are separated from positional hashes: the largest source of failures on most apps.
- **Removed APIs** that old gems still call: `Proc.new` without a block, `URI.escape`.
- **Standard library changes:** `webrick` is gone, `rexml` and `rss` become bundled gems, open-uri stops redefining `Kernel#open`.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### Keyword Arguments Separated From Positional Hashes

**What Changed:**
A hash passed as the last positional argument is no longer converted to keyword arguments (and keywords are no longer converted to a positional hash). 2.7 warned at each call site: `Using the last argument as keyword parameters is deprecated; maybe ** should be added to the call`.

**Detection:**
Run the suite on 2.7 with `RUBYOPT="-W:deprecated"`. Each warning names the call site and, on a second line, the method definition (`The called method ... is defined here`). There is no reliable grep: the problem is the pairing of a call with a definition.

**Fix:**
```ruby
def connect(host, port: 80); end

# BEFORE: works on 2.7 with a warning, raises on 3.0
# ArgumentError (wrong number of arguments (given 2, expected 1))
options = { port: 443 }
connect("example.com", options)

# AFTER
connect("example.com", **options)
# or pass keywords directly
connect("example.com", port: 443)
```

Warnings that point inside a gem need a newer release of that gem; see `references/deprecation-warnings-reference.md` for the triage.

#### `Proc.new` and `proc` Without a Block Raise

**What Changed:**
Inside a method called with a block, `Proc.new` or `proc` with no block used to capture the caller's block. 3.0 raises `ArgumentError: tried to create Proc object without a block`. 2.7 warned (`Capturing the given block using Proc.new is deprecated`).

**Detection:**
```bash
grep -rnE "\bProc\.new\b|\bproc\b" app lib config
```
Read each hit: the ones to fix have no block and no `&` argument. Old gems are the usual source, and they fail at `require` time, so the boot smoke test (Workflow 05) catches them. See `references/known-gotchas-reference.md`, "`Proc.new` with no block (removed in Ruby 3.0)".

**Fix:**
```ruby
# BEFORE
def make_proc
  Proc.new
end

# AFTER
def make_proc(&block)
  block
end
```

#### `URI.escape` and `URI.unescape` Removed

**What Changed:**
Both raise `NoMethodError: undefined method 'escape' for URI:Module`. Ruby 2.7 prints `URI.escape is obsolete` on every call, with or without `-W:deprecated`, but only for the code paths the suite runs.

**Detection:**
```bash
grep -rnE "URI\.(un)?escape\b" app lib config $(bundle show --paths)
```
Grep the bundle too: old gems call these on paths tests rarely reach (URL generation for uploads, for example). See `references/known-gotchas-reference.md` for a gem that does.

**Fix:**
```ruby
# BEFORE
URI.escape(path)

# AFTER: the same RFC 2396 escaping URI.escape did
URI::RFC2396_Parser.new.escape(path)
```
`ERB::Util.url_encode` and `CGI.escape` are not drop-in replacements: they also escape `/` and other reserved characters, so they suit a single query value, not a whole URL.

#### `webrick` Removed From the Standard Library

**What Changed:**
`require "webrick"` raises `LoadError: cannot load such file -- webrick` unless the `webrick` gem is in the Gemfile.

**Detection:**
```bash
grep -rn "webrick" Gemfile.lock app lib config
```
Also check what serves the app in development and test: `rails server` falls back to WEBrick when no other server gem (Puma, Thin) is in the bundle, and some test helpers start a WEBrick server.

**Fix:**
```ruby
# Gemfile
gem "webrick"
```

### 🟡 MEDIUM PRIORITY

#### `rexml` and `rss` Become Bundled Gems

**What Changed:**
They are installed with Ruby but are no longer default gems, so under Bundler they load only if the Gemfile or a dependency's gemspec lists them: `cannot load such file -- rexml/document`.

**Detection:**
```bash
grep -rnE "require ['\"](rexml|rss)" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile
gem "rexml"
```

#### `open-uri` No Longer Redefines `Kernel#open`

**What Changed:**
Requiring `open-uri` used to make `open("https://...")` fetch the URL. From 3.0, `Kernel#open` treats the string as a file path and raises `Errno::ENOENT (No such file or directory @ rb_sysopen - https://...)`. 2.7 warned: `calling URI.open via Kernel#open is deprecated`.

**Detection:**
```bash
grep -rnE "(^|[^.:A-Za-z_])open\(" app lib config
```
Then read each hit for a URL-shaped argument. Tests often miss these, because the test environment stores files locally; see `references/known-gotchas-reference.md`, "`Kernel#open` on a URL".

**Fix:**
```ruby
# BEFORE
open(url).read

# AFTER
URI.parse(url).open.read
```
Not `URI.open(url)`: for a string that is not a URL it falls back to `Kernel#open`, which reads local files and, before 4.0, runs a command for a string starting with `|`.

#### `Hash#each` Always Yields a 2-Element Array

**What Changed:**
`Hash#each` yields one `[key, value]` array. A block with `|k, v|` still destructures it, but a lambda with two required parameters does not: `hash.each(&->(k, v) { })` raises `ArgumentError: wrong number of arguments (given 1, expected 2)`.

**Detection:**
```bash
grep -rnE "\.each(_pair)?\(&" app lib config
```

**Fix:**
```ruby
# BEFORE
hash.each(&->(k, v) { puts k })

# AFTER
hash.each { |k, v| puts k }
```

### 🟢 LOW PRIORITY

#### `$SAFE` Becomes a Plain Global; Taint Methods Warn

**What Changed:**
Assigning `$SAFE` does nothing and raises nothing. `taint`, `untaint`, `trust` and `untrust` have done nothing since 2.7; 3.0 warns about them under `-W:deprecated`, and 3.2 removes them ("Deprecated Methods and Constants Removed" in `version-guides/upgrade-3.1-to-3.2.md`).

**Detection:**
```bash
grep -rnE "\\\$SAFE|\.(un)?taint\b|\.(un)?trust\b" app lib config
```

**Fix:** delete the calls now; they raise on 3.2.

#### `lambda` Without a Literal Block Warns

**What Changed:**
`lambda(&some_proc)` returns the proc unchanged (not a lambda) and warns under `-W:deprecated`. It raises from 3.3.

**Detection:** the deprecation sweep on 3.0 names each call site.

**Fix:** use the proc directly, or write a literal `lambda { }` / `->() { }`.

#### Other Libraries Removed

**What Changed:**
`sdbm` leaves the standard library, and `net-telnet` and `xmlrpc` leave the bundled gems. Many other libraries become default gems (`English`, `set`, `time`, `open-uri`, `net-http` and others), which changes nothing under Bundler.

**Detection:**
```bash
grep -rnE "require ['\"](sdbm|net/telnet|xmlrpc)" app lib config $(bundle show --paths)
```

**Fix:** add the matching gem (`sdbm`, `net-telnet`, `xmlrpc`) to the Gemfile.

#### Pattern Matching No Longer Experimental

**What Changed:**
`case/in` stops printing `Pattern matching is experimental` on every use. No code change needed.

---

## What to Check Before Bumping

1. Run the deprecation sweep on 2.7 (`references/deprecation-warnings-reference.md`): this hop has more warnings to fix than any other, mostly keyword arguments.
2. Grep the bundle for `URI.escape` and `Proc.new` (commands above): gems hit them at boot.
3. Check what serves the app in development and test, and add `webrick` if it is WEBrick.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `ArgumentError: wrong number of arguments (given 2, expected 1)` on a method that takes keywords | "Keyword Arguments Separated From Positional Hashes": add `**` |
| `ArgumentError: tried to create Proc object without a block` | "`Proc.new` and `proc` Without a Block Raise": take `&block` |
| `NoMethodError: undefined method 'escape' for URI:Module` | "`URI.escape` and `URI.unescape` Removed": `URI::RFC2396_Parser.new.escape` |
| `LoadError: cannot load such file -- webrick` | "`webrick` Removed From the Standard Library": add the gem |
| `LoadError: cannot load such file -- rexml/document` | "`rexml` and `rss` Become Bundled Gems": add the gem |
| `Errno::ENOENT (No such file or directory @ rb_sysopen - https://...)` | "`open-uri` No Longer Redefines `Kernel#open`": `URI.parse(url).open` |
| `ArgumentError: wrong number of arguments (given 1, expected 2)` from `each` | "`Hash#each` Always Yields a 2-Element Array": use a block |
