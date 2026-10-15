# Ruby 3.1 → 3.2 Upgrade Guide

**Sources:** [NEWS for 3.2.0](https://github.com/ruby/ruby/blob/v3_2_0/NEWS.md); behavior checked in the official `ruby:3.1` and `ruby:3.2` Docker images.

---

## Overview

Methods and constants deprecated since 2.7 and 3.0 are removed, and the breakage is mostly inside old gems, at boot.
- **`File.exists?`, `Fixnum` and the taint methods** raise.
- **`Struct`** takes keyword arguments without `keyword_init`, which changes call sites 3.1 warned about.
- **Building Ruby from source** now needs the system `libyaml`.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### `File.exists?` and `Dir.exists?` Removed

**What Changed:**
Both raise `NoMethodError: undefined method 'exists?' for File:Class`. 3.0 and 3.1 warned under `-W:deprecated`.

**Detection:**
```bash
grep -rnE "(File|Dir)\.exists\?" app lib config $(bundle show --paths)
```
Gems that have gone years without a release still call these, often at `require` time.

**Fix:**
```ruby
# BEFORE
File.exists?(path)

# AFTER
File.exist?(path)
```
For a gem with no fixed release, `ruby3-backward-compatibility` (or a one-line initializer defining `File.exists?`) restores the method; load it before the gem.

#### `Fixnum` and `Bignum` Removed

**What Changed:**
Both raise `NameError: uninitialized constant Fixnum`. They have been aliases of `Integer` since 2.4, and warned since then.

**Detection:**
```bash
grep -rnE "\b(Fixnum|Bignum)\b" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# BEFORE
value.is_a?(Fixnum)

# AFTER
value.is_a?(Integer)
```

#### Taint and Trust Methods Removed

**What Changed:**
`taint`, `untaint`, `tainted?`, `trust`, `untrust` and `untrusted?` raise `NoMethodError`. They have done nothing since 2.7.

**Detection:**
```bash
grep -rnE "\.(un)?(taint|trust)(ed)?\b|\.untrusted\?" app lib config $(bundle show --paths)
```

**Fix:** delete the calls. `tainted?` and `untrusted?` always returned `false`, so a condition on them can go too.

### 🟡 MEDIUM PRIORITY

#### `Struct` Accepts Keyword Arguments Without `keyword_init`

**What Changed:**
`Point.new(x: 1, y: 2)` fills the members. On 3.1 the same call passed one hash to the first member, with the warning `Passing only keyword arguments to Struct#initialize will behave differently from Ruby 3.2`. Call sites that relied on the old meaning raise `ArgumentError: unknown keywords` when the keys are not member names, and silently fill the members when they are.

**Detection:** the 3.1 warnings name every call site; run the sweep on 3.1 before bumping.

**Fix:**
```ruby
Settings = Struct.new(:options, :retries)

# BEFORE: on 3.1, options == { timeout: 5 }; on 3.2, ArgumentError (unknown keywords: timeout)
Settings.new(timeout: 5)

# AFTER: keep the hash as one positional argument
Settings.new({ timeout: 5 })
```
A hash held in a variable (`Settings.new(opts)`) stays positional on both; only literal keywords and `**opts` change meaning.

#### `Kernel#=~` Removed

**What Changed:**
`=~` on an object that is not a `String`, `Regexp` or `Symbol` raises `NoMethodError: undefined method '=~'`. It used to return `nil`, so code like `value =~ /x/` with a `nil` or `Integer` value silently did nothing.

**Detection:** the deprecation sweep on 3.1 (`deprecated Object#=~ is called on ...`) names each call site; a grep for `=~` finds too many legitimate string matches.

**Fix:**
```ruby
# BEFORE
value =~ /\A\d+\z/

# AFTER
value.to_s =~ /\A\d+\z/
# or, when value may be nil and should not match
value.is_a?(String) && value.match?(/\A\d+\z/)
```

#### Ruby Builds Need the System `libyaml`

**What Changed:**
Psych no longer bundles the `libyaml` sources (and Fiddle no longer bundles `libffi`). Building Ruby from source (a custom Docker image, `ruby-build`, `asdf`) on a machine without `libyaml-dev` (Debian/Ubuntu) or `libyaml` (Homebrew) produces a Ruby where `require "yaml"` fails.

**Detection:**
```bash
ruby -ryaml -e 'puts Psych::LIBYAML_VERSION'
```

**Fix:** install the package before building: `apt-get install libyaml-dev libffi-dev`. The official `ruby:3.2` images already have it.

### 🟢 LOW PRIORITY

#### Other Removed Constants and Methods

**What Changed:**
`Random::DEFAULT`, `Struct::Group` and `Struct::Passwd` raise `NameError`; `Method#public?`, `#private?`, `#protected?` (and the `UnboundMethod` versions) raise `NoMethodError`.

**Detection:**
```bash
grep -rnE "Random::DEFAULT|Struct::(Group|Passwd)|\.(public|private|protected)\?" app lib config
```

**Fix:** `Random.rand` and the other `Random` class methods; `Etc::Group` / `Etc::Passwd`; `owner.public_method_defined?(name)` and its siblings.

#### Error Messages Are Printed Without Escaping

**What Changed:**
The error printer no longer escapes control characters and backslashes in a message, and it prints `Exception#detailed_message` (new) instead of `#message`. The error_highlight snippet that 3.1 put in `message` moves to `detailed_message`, so `message` is plain again.

#### `Data.define` Added (Additive)

**What Changed:**
A new immutable value-object class next to `Struct`. Nothing breaks.

```ruby
Point = Data.define(:x, :y)
Point.new(x: 1, y: 2)
```

#### `Regexp.timeout=` Added (Additive)

**What Changed:**
A global or per-`Regexp` timeout against regular expression denial of service. Optional; worth setting for apps that match user input with complex patterns.

---

## What to Check Before Bumping

1. Run the deprecation sweep on 3.1: every removal above warned there under `-W:deprecated`.
2. Grep the app and the bundle for the removed methods and constants (commands above); an old gem calling `File.exists?` fails at boot.
3. If the image builds Ruby from source, add `libyaml-dev` before building 3.2.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `NoMethodError: undefined method 'exists?' for File:Class` (or `Dir`) | "`File.exists?` and `Dir.exists?` Removed": `exist?` |
| `NameError: uninitialized constant Fixnum` (or `Bignum`) | "`Fixnum` and `Bignum` Removed": `Integer` |
| `NoMethodError: undefined method 'taint'` (or `untaint`, `trust`, ...) | "Taint and Trust Methods Removed": delete the call |
| `NoMethodError: undefined method '=~'` | "`Kernel#=~` Removed": check the type first |
| `ArgumentError: unknown keywords` from a `Struct.new` call, or a hash spread over Struct members | "`Struct` Accepts Keyword Arguments Without `keyword_init`": pass a hash literal |
| `cannot load such file -- psych` or `yaml` on a Ruby built from source | "Ruby Builds Need the System `libyaml`": install `libyaml-dev` |
| `NameError: uninitialized constant Random::DEFAULT` | "Other Removed Constants and Methods": `Random` class methods |
