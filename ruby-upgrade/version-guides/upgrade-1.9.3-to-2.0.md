# Ruby 1.9.3 → 2.0 Upgrade Guide

**Sources:** [NEWS for 2.0.0](https://github.com/ruby/ruby/blob/v2_0_0_0/NEWS); behavior checked on Ruby 1.9.3-p551 (built from source) and the official `ruby:2.1` Docker image. No `ruby:2.0` image can be pulled any more (see `references/legacy-ruby-docker-reference.md`), so 2.0-only behavior rests on the NEWS.

---

## Overview

- **Removed libraries:** `iconv` and the Syck YAML engine.
- **Behavior changes** that old gems trip on: `respond_to?` for protected methods, `String#lines` returning an array.
- **Native extensions** must build against 2.0; most gems of the 1.9.3 era have a release that does.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### `iconv` Removed

**What Changed:**
`require "iconv"` raises `LoadError: cannot load such file -- iconv`. 1.9.3 warned on load (`iconv will be deprecated in the future, use String#encode instead`).

**Detection:**
```bash
grep -rnE "require ['\"]iconv|Iconv" app lib config $(bundle show --paths)
```

**Fix:**
```ruby
# BEFORE
Iconv.conv("ASCII//TRANSLIT", "UTF-8", text)

# AFTER
text.encode("ASCII", invalid: :replace, undef: :replace, replace: "")
```
`encode` drops what it cannot convert instead of transliterating (`é` to `e`); where transliteration matters, `I18n.transliterate` or `ActiveSupport::Inflector.transliterate` does it. A gem that still needs Iconv can use the `iconv` gem.

#### Native Extensions Need a Release Built for 2.0

**What Changed:**
Every gem with a C extension compiles again on the new Ruby. Gems from the 1.9 era that use C APIs removed later (`TRAP_BEG`, removed in 2.2) build here but fail on a later hop, so moving them now saves a second pass.

**Detection:** `bundle install` on 2.0 names each gem that fails to build.

**Fix:** bump the gem to its first release that supports the target Ruby; `references/legacy-gotchas-reference.md` lists the ones seen in real upgrades.

### 🟡 MEDIUM PRIORITY

#### `respond_to?` Returns `false` for Protected Methods

**What Changed:**
`obj.respond_to?(:name)` returns `false` when `name` is protected, unless the second argument is `true`. On 1.9.3 it returned `true`. Code (often in old gems) that checks `respond_to?` before calling a protected method now takes the other branch.

**Detection:**
```bash
grep -rn "respond_to?" app lib config
```
Read each hit whose method is protected.

**Fix:** `respond_to?(:name, true)` where the caller is allowed to call it, or make the method public.

#### `String#lines`, `#chars`, `#bytes` Return Arrays

**What Changed:**
They return arrays instead of enumerators (a block is still accepted), and the `IO`/`StringIO` versions are deprecated. `str.lines.with_index(1) { }` no longer works, nor `str.lines.next`.

**Detection:**
```bash
grep -rnE "\.(lines|chars|bytes)\.(with_index|next|rewind)" app lib config
```

**Fix:** `str.each_line.with_index(1) { |line, n| }`.

#### Syck YAML Engine Removed

**What Changed:**
YAML always uses Psych (libyaml). `YAML::ENGINE.yamler = "syck"` raises, and YAML that only Syck accepted (some hand-written fixtures and old serialized columns) fails to parse.

**Detection:**
```bash
grep -rn "yamler\|Syck" app lib config spec test
```

**Fix:** remove the engine switch and re-check the YAML files it was protecting with `ruby -ryaml -e 'YAML.load_file(ARGV[0])' file.yml`.

### 🟢 LOW PRIORITY

#### Default Source Encoding Is UTF-8

**What Changed:**
A source file with non-ASCII literals no longer needs `# encoding: utf-8` (1.9.3 raised `invalid multibyte char (US-ASCII)` without it). A file whose literals are in another encoding, such as Latin-1, now needs its own magic comment.

#### `Proc#==` Compares Identity

**What Changed:**
Two procs are `==` only when they are the same object; `proc.dup == proc` is `false`.

#### Keyword Arguments and `%i` Added (Additive)

**What Changed:**
`def m(a, key: 1)` and `%i[a b]` exist from 2.0. Nothing breaks.

---

## What to Check Before Bumping

1. Grep the bundle for `iconv` and `yamler`.
2. Run `bundle install` on 2.0 and list every native gem that fails; check each one's release history for 2.2 and later too.
3. Grep for `respond_to?` on protected methods.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `LoadError: cannot load such file -- iconv` | "`iconv` Removed": `String#encode` |
| A gem's C extension fails to compile | "Native Extensions Need a Release Built for 2.0": bump the gem |
| A branch on `respond_to?` stops running | "`respond_to?` Returns `false` for Protected Methods": pass `true` |
| `NoMethodError: undefined method 'with_index' for [...]:Array` | "`String#lines`, `#chars`, `#bytes` Return Arrays": `each_line` |
| `Psych::SyntaxError` on YAML that loaded on 1.9.3 | "Syck YAML Engine Removed": fix the YAML |
