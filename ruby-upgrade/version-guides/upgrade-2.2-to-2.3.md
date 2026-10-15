# Ruby 2.2 → 2.3 Upgrade Guide

**Sources:** [NEWS for 2.3.0](https://github.com/ruby/ruby/blob/v2_3_0/NEWS); behavior checked in the official `ruby:2.2` and `ruby:2.3` Docker images.

---

## Overview

- **Old rspec-core breaks every spec** on 2.3: the suite stops running before it tests anything.
- **`did_you_mean`** adds suggestions to every `NameError` and `NoMethodError` message.
- **`rake` and `net-telnet`** leave the standard library.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

#### rspec-core Before 2.14 Fails Every Spec

**What Changed:**
Settings added with `add_setting` (`fixture_path`, `use_transactional_fixtures` and the others rspec-rails adds) become private on 2.3 in rspec-core 2.12, so every spec file fails with `private method 'fixture_path' called for #<RSpec::Core::Configuration>`. *Reproduced:* rspec-core 2.12.2's reader is public on 2.1 and 2.2 and private on 2.3; 2.14.8 works on 2.3.

**Detection:**
```bash
grep -E "^    rspec-core \(" Gemfile.lock
```

**Fix:** move to rspec 2.14 on 2.2, in its own commit, before the hop. See `references/legacy-gotchas-reference.md` for the rspec-core 2.14 follow-ups on later Rubies.

### 🟡 MEDIUM PRIORITY

#### `did_you_mean` Adds Suggestions to Error Messages

**What Changed:**
The `did_you_mean` gem is bundled and loaded by default, and it appends suggestions to the message: ``"undefined method `starts_with?' for \"x\":String\nDid you mean?  start_with?"``. Tests that compare a `NameError` or `NoMethodError` message with `eq` fail.

**Detection:**
```bash
grep -rnE "\.message\)?\s*(\.to\s+eq|==|\.should\s*==)|assert_equal.*\.message" spec test
```

**Fix:** compare with `include` or `match`, or run the suite with `RUBYOPT="--disable-did_you_mean"` while it is being fixed.

#### `rake` Leaves the Standard Library

**What Changed:**
`rake` becomes a bundled gem. Under Bundler, `require "rake"` needs it in the Gemfile or in a dependency's gemspec; Rails apps already have it through `railties`.

**Fix:** `gem "rake"` in the Gemfile when the app requires it directly.

#### `net-telnet` Leaves the Standard Library

**What Changed:**
`Net::Telnet` becomes the bundled `net-telnet` gem: under Bundler, `require "net/telnet"` needs `gem "net-telnet"`.

### 🟢 LOW PRIORITY

#### `$SAFE = 2` and `3` Raise

**What Changed:**
`$SAFE` levels 2 and 3 raise `ArgumentError: $SAFE=2 to 4 are obsolete` (level 4 has raised since 2.1).

#### Safe Navigation and Frozen String Literals (Additive)

**What Changed:**
`obj&.method` and the `# frozen_string_literal: true` magic comment exist from 2.3. Neither changes existing code.

#### `Enumerable#chunk` and `#slice_before` Drop `initial_state`

**What Changed:**
The deprecated state argument is gone; keep state in a local variable.

---

## What to Check Before Bumping

1. Check the locked rspec-core: anything before 2.14 moves first, on 2.2.
2. Grep the suite for exact error-message comparisons.
3. Check that `rake` and `net-telnet` are in the Gemfile if the app requires them.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| `private method 'fixture_path' called for #<RSpec::Core::Configuration>` in every spec | "rspec-core Before 2.14 Fails Every Spec": rspec 2.14 |
| An expected error message now ends with `Did you mean?` | "`did_you_mean` Adds Suggestions to Error Messages": compare with `include` |
| `LoadError: cannot load such file -- rake` under Bundler | "`rake` Leaves the Standard Library": add the gem |
| `LoadError: cannot load such file -- net/telnet` | "`net-telnet` Leaves the Standard Library": add the gem |
| `ArgumentError: $SAFE=2 to 4 are obsolete` | "`$SAFE = 2` and `3` Raise": remove it |
