# Ruby 3.3 → 3.4 Upgrade Guide

**Sources:** [NEWS for 3.4.0](https://github.com/ruby/ruby/blob/v3_4_0/NEWS.md); behavior checked in the official `ruby:3.3` and `ruby:3.4` Docker images.

---

## Overview

- **Twelve default gems become bundled gems.** Under Bundler they must be in the Gemfile, and old gems (Active Support 7.0 among them) require them without declaring them: the main boot breaker of this hop.
- **Old Thor fails to load**, which takes down every CLI built on it.
- **Error messages, backtraces and `Hash#inspect` change format**, which breaks tests that assert on them.
- **Prism becomes the default parser.**

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### Twelve Default Gems Become Bundled Gems

**What Changed:**
`csv`, `base64`, `bigdecimal`, `mutex_m`, `observer`, `abbrev`, `getoptlong`, `drb`, `nkf`, `syslog`, `resolv-replace` and `rinda` are installed with Ruby but, under Bundler, load only if the Gemfile or a gemspec lists them: `LoadError: cannot load such file -- mutex_m`. Active Support 7.0.8, for example, requires `mutex_m`, `bigdecimal` and `base64` without declaring them, plus `drb` for parallel tests (`active_support/testing/parallelization`); 7.1.0 declares them. Adding only the gem in the first error just moves the failure to the next one, so add the whole set.

**Detection:**
Ruby 3.3 under Bundler 2.5+ warned about each one (see "Warnings for 3.4's Bundled Gems Need Bundler 2.5" in `version-guides/upgrade-3.2-to-3.3.md`). Without those warnings:
```bash
grep -rnE "require ['\"](csv|base64|bigdecimal|mutex_m|observer|abbrev|getoptlong|drb|nkf|syslog|resolv-replace|rinda)['\"/]" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile: the ones the app or its gems require
gem "base64"
gem "bigdecimal"
gem "drb"
gem "mutex_m"
```
Add them on 3.3, where they are harmless. If an old dependency pins an old line of one of them (`bigdecimal` 1.x, say), pin the Gemfile entry to a version that still builds on 3.4.

#### Thor Before 1.2.0 Fails to Load

**What Changed:**
`DidYouMean::SPELL_CHECKERS[]=` and `.merge!` are removed. Thor 1.1.0 and earlier call `merge!` when `thor` is required, so they raise `NameError: uninitialized constant DidYouMean::SPELL_CHECKERS`, and every command built on Thor (Rails generators, many gem CLIs) fails. Checked: Thor 1.1.0 fails on 3.4, 1.2.0 loads.

**Detection:**
```bash
grep -E "^    thor \(" Gemfile.lock
```

**Fix:**
```ruby
# Gemfile
gem "thor", ">= 1.2.0"
```
If another gem caps Thor below 1.2, that gem needs a newer release first.

Bundler vendors its own Thor, so an old `BUNDLED WITH` fails the same way before any app code runs: when the lockfile names Bundler 2.2.33 or earlier, `bundle install` on 3.4 installs that Bundler and dies in `bundler/vendor/thor/lib/thor/error.rb`. *Reproduced:* 2.1.4 and 2.2.33 fail, 2.3.27 and 2.4.22 work. Move `BUNDLED WITH` (`bundle update --bundler`) on 3.3 first.

### 🟡 MEDIUM PRIORITY

#### Error Messages and Backtraces Change Format

**What Changed:**
Messages and backtraces quote with a single quote instead of a backtick (``undefined method `foo'`` becomes `undefined method 'foo'`), and backtraces show the class before the method (`in 'Object#foo'` instead of ``in `foo'``). Tests that assert on message or backtrace text fail.

**Detection:**
```bash
grep -rn "undefined method \`" spec test
grep -rnE "in \`[a-z_]+'" spec test
```

**Fix:**
```ruby
# BEFORE
expect { call }.to raise_error(NoMethodError, "undefined method `name' for nil")

# AFTER: accept either quote
expect { call }.to raise_error(NoMethodError, /undefined method .name. for nil/)
```

#### `Hash#inspect` Changes Format

**What Changed:**
Symbol keys print as `{user: 1}` and other keys get spaces around `=>`: `{"user" => 1}`. Tests and snapshots that compare `inspect` output (or string-interpolated hashes) fail.

**Detection:**
```bash
grep -rnE "\{:[a-z_]+=>|\"=>" spec test
```

**Fix:** compare the hash itself instead of its text; regenerate snapshots on 3.4.

#### Prism Becomes the Default Parser

**What Changed:**
Ruby parses source with Prism instead of `parse.y`. Standard code parses the same. Code that relied on something the old parser accepted by accident can raise `SyntaxError`, and tools that walk Ruby's AST (`Ripper`, `RubyVM::AbstractSyntaxTree`) can see different shapes.

**Detection:** the boot smoke test and the full suite; there is no grep for "syntax the old parser tolerated". For tools, check the changelog of every linter, formatter or code generator that runs in the build.

**Fix:** fix the reported syntax. `ruby --parser=parse.y` runs the old parser while a tool catches up.

### 🟢 LOW PRIORITY

#### Mutating a String Literal Warns

**What Changed:**
In a file without the `frozen_string_literal` comment, mutating a string literal warns under `-W:deprecated`: `literal string will be frozen in the future`. Nothing breaks yet.

**Fix:**
```ruby
# BEFORE
buffer = ""
buffer << "line"

# AFTER
buffer = +""
buffer << "line"
```

#### `it` Refers to the First Block Parameter (Additive)

**What Changed:**
`[1, 2].map { it * 2 }` works. A method named `it` called with no arguments inside a block with no parameters now means the parameter instead; 3.3 warned about these.

#### `Net::HTTP` Deprecated Constants Removed

**What Changed:**
`Net::HTTPSuccessCode`, `Net::HTTPRetriableCode`, `Net::HTTPClientErrorCode`, `Net::HTTPServerErrorCode`, `Net::HTTPFatalErrorCode`, `Net::HTTPRedirectionCode`, `Net::HTTPInformationCode`, `Net::HTTP::ProxyMod`, `Net::NetPrivate::HTTPRequest`, `Net::HTTPResponseReceiver` and `Net::HTTPResponceReceiver` raise `NameError`. They were deprecated in 2012.

**Fix:** `Net::HTTPSuccess`, `Net::HTTPClientError` and the other response classes.

#### URI Defaults to an RFC 3986 Parser

**What Changed:**
`URI::DEFAULT_PARSER` is now `URI::RFC3986_Parser`, so a URI the RFC 2396 parser accepted can parse differently. Code that depends on the old parsing can use `URI::RFC2396_Parser.new` explicitly.

#### `Float()` and `String#to_f` Accept a Missing Decimal Part

**What Changed:**
`Float("1.")` returns `1.0` instead of raising, and `"1.E-1".to_f` returns `0.1` instead of `1.0`. Validation that relied on `Float()` raising for `"1."` now accepts it.

#### Other Removals

**What Changed:**
`Refinement#refined_class` is removed (use `#target`), and `Timeout.timeout` rejects negative values.

---

## What to Check Before Bumping

1. On 3.3, after relocking with Bundler 2.5+, collect the bundled-gem warnings under `bundle exec` and add every gem they name.
2. Check the locked Thor version (1.2.0 or later).
3. Grep the suite for asserted error messages, backtraces and `inspect` output.
4. Check that every linter and code generator in the build has a release that knows 3.4 (see `references/known-gotchas-reference.md`, "A pinned linter/analyzer rejects the *new* Ruby").

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `LoadError: cannot load such file -- mutex_m` (or `csv`, `base64`, `bigdecimal`, `drb`, ...) | "Twelve Default Gems Become Bundled Gems": add the gem |
| `NameError: uninitialized constant DidYouMean::SPELL_CHECKERS` from `thor/error.rb` | "Thor Before 1.2.0 Fails to Load": Thor 1.2.0+ |
| The same error from `bundler/vendor/thor`, when running `bundle` itself | "Thor Before 1.2.0 Fails to Load": move `BUNDLED WITH` to 2.3+ |
| An expected message has a backtick where 3.4 prints `'` | "Error Messages and Backtraces Change Format": accept either quote |
| An expected `{:a=>1}` now prints `{a: 1}` | "`Hash#inspect` Changes Format": compare the hash |
| `SyntaxError` in code that parsed on 3.3 | "Prism Becomes the Default Parser": fix the syntax, `--parser=parse.y` meanwhile |
| `warning: literal string will be frozen in the future` | "Mutating a String Literal Warns": `+""` or `.dup` |
| `NameError: uninitialized constant Net::HTTPSuccessCode` | "`Net::HTTP` Deprecated Constants Removed": `Net::HTTPSuccess` |
| `RuboCop found unknown Ruby version: 3.4` | `references/known-gotchas-reference.md`: bump the analyzer |
