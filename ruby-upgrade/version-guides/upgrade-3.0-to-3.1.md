# Ruby 3.0 → 3.1 Upgrade Guide

**Sources:** [NEWS for 3.1.0](https://github.com/ruby/ruby/blob/v3_1_0/NEWS.md); behavior checked in the official `ruby:3.0`, `ruby:3.1` and `ruby:3.2` Docker images.

---

## Overview

A smaller surface than 2.7 → 3.0, but two changes break boot on many apps:
- **Psych 4:** `YAML.load` refuses dates, custom classes and aliases.
- **Seven default gems become bundled gems**, `net-smtp` among them.
- **error_highlight** adds a code snippet to every `Exception#message`, on 3.1 only.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### Psych 4: `YAML.load` Becomes `safe_load`

**What Changed:**
`YAML.load` and `YAML.load_file` only accept basic types. A `Date`, a `Time`, a custom class raises `Psych::DisallowedClass: Tried to load unspecified class: Date`, and an alias (`<<: *default`) raises `Psych::BadAlias: Unknown alias` (`Psych::AliasesNotEnabled` from 3.2). Symbols still load. This breaks apps and old gems that read trusted YAML with such content: fixtures, serialized columns, i18n files, `database.yml` with aliases on an old Rails.

**Detection:**
```bash
grep -rnE "YAML\.(load|load_file)\b|Psych\.load\b" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# BEFORE
YAML.load_file(path)

# AFTER, for trusted files: works on 3.0 and 3.1
YAML.unsafe_load_file(path)

# AFTER, when the file only needs a known set of classes
YAML.safe_load(File.read(path), permitted_classes: [Date, Time], aliases: true)
```
`aliases:` on `load_file` raises `unknown keyword: :aliases` on 3.0, so prefer `unsafe_load_file` for code that runs on both sides of the hop. For a gem that calls `YAML.load` and has no release for Psych 4, patch the one call site in an initializer and spec it.

#### `net-smtp`, `net-imap`, `net-pop` and Four More Become Bundled Gems

**What Changed:**
`net-ftp`, `net-imap`, `net-pop`, `net-smtp`, `matrix`, `prime` and `debug` move from default gems to bundled gems: installed with Ruby, but under Bundler they load only if the Gemfile or a dependency's gemspec lists them. `net-smtp` is the one apps hit: the `mail` gem declares `net-smtp`, `net-imap` and `net-pop` only from 2.8.0, so mail delivery on an older `mail` fails.

**Detection:**
```bash
grep -E "^    mail \(" Gemfile.lock
grep -rnE "require ['\"](net/(smtp|imap|pop|ftp)|matrix|prime)" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# Gemfile: the ones the app or an old gem requires
gem "net-smtp", require: false
gem "net-imap", require: false
gem "net-pop", require: false
```
Or move `mail` to 2.8.0+, which declares them.

### 🟡 MEDIUM PRIORITY

#### error_highlight Adds a Snippet to `Exception#message`

**What Changed:**
On 3.1, `error_highlight` appends the failing line and a `^^^^` marker to the `message` of `NameError`/`NoMethodError` raised from a source file: ``"undefined method `zork' for nil:NilClass\n\n  nil.zork\n     ^^^^^"``. Tests that compare `e.message` with `eq` fail; `match` and `include` still pass. RSpec's `raise_error(Klass, "message")` is not affected: it compares `original_message`, which error_highlight leaves alone (checked in rspec-expectations 3.12.3). Ruby 3.2 moves the snippet to `detailed_message`, so `message` is plain again.

**Detection:**
```bash
grep -rnE "\.message\)?\s*(\.to\s+eq|==|\.should\s*==)|assert_equal.*\.message" spec test
```

**Fix:** compare with `include` / `match`, or run the suite with `RUBYOPT="--disable-error_highlight"` until the next hop.

### 🟢 LOW PRIORITY

#### `Struct#initialize` With Only Keyword Arguments Warns

**What Changed:**
A Struct created without `keyword_init: true` and called with only keywords (`Point.new(x: 1, y: 2)`) treats them as one positional hash, and 3.1 warns: `Passing only keyword arguments to Struct#initialize will behave differently from Ruby 3.2`. In 3.2 those keywords fill the members.

**Detection:** the deprecation sweep on 3.1 names each call site.

**Fix:**
```ruby
# BEFORE: changes meaning on 3.2
Point.new(x: 1, y: 2)

# AFTER: keeps the 3.1 meaning
Point.new({ x: 1, y: 2 })
# or declare the intent
Point = Struct.new(:x, :y, keyword_init: true)
```

#### `debug` Replaces `lib/debug.rb`

**What Changed:**
`require "debug"` now loads the `debug` gem (a bundled gem), not the old stdlib debugger. Apps that used `byebug` or `pry` are not affected.

#### Hash and Keyword Value Omission (Additive)

**What Changed:**
`{x:, y:}` and `call(x:)` are shorthand for `{x: x, y: y}` and `call(x: x)`. Nothing breaks; only relevant once the codebase targets 3.1+.

---

## What to Check Before Bumping

1. Run the deprecation sweep on 3.0.
2. Grep the app and the bundle for `YAML.load` / `YAML.load_file` (Psych 4) and check the `mail` version (bundled `net-*` gems).
3. Grep the suite for exact message comparisons (error_highlight).

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `Psych::DisallowedClass: Tried to load unspecified class: Date` (or `Time`, or a custom class) | "Psych 4: `YAML.load` Becomes `safe_load`": `unsafe_load_file` for trusted files |
| `Psych::BadAlias: Unknown alias` | "Psych 4: `YAML.load` Becomes `safe_load`": `aliases: true` or `unsafe_load_file` |
| `LoadError: cannot load such file -- net/smtp` | "`net-smtp`, `net-imap`, `net-pop` and Four More Become Bundled Gems": add the gem or `mail` 2.8+ |
| An expected error message now ends with a code line and `^^^^` | "error_highlight Adds a Snippet to `Exception#message`": compare with `include` |
| `warning: Passing only keyword arguments to Struct#initialize will behave differently from Ruby 3.2` | "`Struct#initialize` With Only Keyword Arguments Warns": pass a hash literal |
