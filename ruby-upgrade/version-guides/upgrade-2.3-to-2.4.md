# Ruby 2.3 → 2.4 Upgrade Guide

**Sources:** [NEWS for 2.4.0](https://github.com/ruby/ruby/blob/v2_4_0/NEWS); behavior checked in the official `ruby:2.3` and `ruby:2.4` Docker images.

---

## Overview

- **`Fixnum` and `Bignum` merge into `Integer`.** Ruby code keeps working (the constants become warning aliases), but C extensions that use the old C constants stop compiling.
- **Output formats change** in ways tests notice: `BigDecimal#to_s`, Unicode case mapping, `DateTime#to_time` keeping its offset.
- **OpenSSL 1.1** is supported from this Ruby on, which frees the base image.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### C Extensions Using `rb_cFixnum` or `rb_cBignum` Fail to Compile

**What Changed:**
With the Integer unification, the C constants `rb_cFixnum` and `rb_cBignum` are removed. Gems whose extension references them fail in `bundle install`: `error: 'rb_cFixnum' undeclared`.

**Detection:** `bundle install` on 2.4; each failing gem is named. *Reproduced:* `json` 1.8.3 fails, 1.8.6 builds.

**Fix:** bump each one to a release that builds on 2.4; `references/legacy-gotchas-reference.md` lists the ones seen in real upgrades.

### 🟡 MEDIUM PRIORITY

#### `1.class` Is `Integer`; `Fixnum` and `Bignum` Warn

**What Changed:**
`Fixnum` and `Bignum` are aliases of `Integer` and warn on use (`constant ::Fixnum is deprecated`). `is_a?(Fixnum)` still works. What breaks is code that compares class *names*: `value.class.name == "Fixnum"`, a `case` on `value.class.to_s`, or a hash keyed by `"Fixnum"`. The constants are removed in 3.2, so replacing them now saves a pass.

**Detection:**
```bash
grep -rnE "\b(Fixnum|Bignum)\b" app lib config
```

**Fix:**
```ruby
# BEFORE
value.is_a?(Fixnum)

# AFTER
value.is_a?(Integer)
```

#### `BigDecimal#to_s` Uses a Lowercase `e`

**What Changed:**
Ruby 2.4 ships bigdecimal 1.3, and `BigDecimal("12.5").to_s` returns `"0.125e2"` instead of `"0.125E2"`. Tests and stored strings that compare the scientific form break.

**Detection:**
```bash
grep -rnE "[0-9]E[0-9+-]" spec test
```

**Fix:** compare numbers, or format explicitly (`to_s("F")` gives `"12.5"` on every version).

#### Unicode Case Mapping

**What Changed:**
`upcase`, `downcase`, `capitalize` and `swapcase` change non-ASCII letters too: `"é".upcase` is `"É"` on 2.4 and `"é"` on 2.3. Code that relied on ASCII-only case mapping (identifiers, domain names, case-insensitive keys) needs the `:ascii` option.

**Fix:** `str.downcase(:ascii)` where only ASCII letters may change.

#### `xmlrpc` Becomes a Bundled Gem; `tk` Removed

**What Changed:**
Under Bundler, `require "xmlrpc/client"` needs `gem "xmlrpc"` in the Gemfile. `tk` is no longer shipped.

**Fix:** add the gem.

### 🟢 LOW PRIORITY

#### `DateTime#to_time` and `Time#to_time` Keep the Offset

**What Changed:**
`DateTime.parse("2020-01-01T10:00:00+05:00").to_time.utc_offset` is `18000` on 2.4; on 2.3 the result was converted to the local zone. Tests that compare `to_s` of the converted time can change.

#### `Array#sum` Added

**What Changed:**
`Array#sum` and `Enumerable#sum` exist natively and use compensated summation for floats: `[0.1, 0.2, 0.3].sum` is `0.6`, while `inject(:+)` gives `0.6000000000000001`. Libraries that defined their own `sum` (Active Support, facets) may now get Ruby's.

#### `TRUE`, `FALSE` and `NIL` Deprecated

**What Changed:**
The constants warn (`constant ::TRUE is deprecated`); use the literals.

#### OpenSSL 1.1 Supported

**What Changed:**
Ruby 2.4 ships the openssl gem 2.0, the first that builds against OpenSSL 1.1. Older Rubies need OpenSSL 1.0.x, so this is the first hop that can move the base image forward; see `references/legacy-ruby-docker-reference.md`.

---

## What to Check Before Bumping

1. Run `bundle install` on 2.4 and bump every native gem that fails.
2. Grep for `Fixnum`/`Bignum` and for class-name comparisons.
3. Grep the suite for scientific-notation strings and non-ASCII case assumptions.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `error: 'rb_cFixnum' undeclared` while building a gem | "C Extensions Using `rb_cFixnum` or `rb_cBignum` Fail to Compile": bump the gem |
| `warning: constant ::Fixnum is deprecated` | "`1.class` Is `Integer`; `Fixnum` and `Bignum` Warn": `Integer` |
| An expected `"0.125E2"` is now `"0.125e2"` | "`BigDecimal#to_s` Uses a Lowercase `e`": compare numbers |
| A non-ASCII letter changes case where it did not before | "Unicode Case Mapping": `:ascii` |
| `LoadError: cannot load such file -- xmlrpc/client` | "`xmlrpc` Becomes a Bundled Gem; `tk` Removed": add the gem |
