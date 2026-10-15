# Ruby 2.0 → 2.1 Upgrade Guide

**Sources:** [NEWS for 2.1.0](https://github.com/ruby/ruby/blob/v2_1_0/NEWS); behavior checked on Ruby 1.9.3-p551 (built from source) and the official `ruby:2.1` Docker image. No `ruby:2.0` image can be pulled any more, so 2.0-to-2.1 differences rest on the NEWS.

---

## Overview

A small hop. Nothing in the NEWS stops a typical app from booting; the changes are in visibility inside `eval`, GC tuning variables and a few removals.

---

## Breaking Changes

### 🔴 HIGH PRIORITY

None for most apps. Gems with native extensions need a release built for 2.1, which the boot smoke test (Workflow 05) catches.

### 🟡 MEDIUM PRIORITY

#### `private` Inside `eval` No Longer Leaks Out

**What Changed:**
`eval`, `instance_eval` and `module_eval` with a string copy the scope of the caller, so a bare `private`, `protected`, `public` or `module_function` inside the evaluated string no longer changes the visibility of methods defined after it, outside the string. *Reproduced:* `class Foo; eval "private"; def bar; end; end` leaves `bar` private on 1.9.3 and public on 2.1. Metaprogramming gems that generated a `private` section this way expose methods they meant to hide (or call them as private from outside, if the reverse was assumed).

**Detection:**
```bash
grep -rnE "eval\s*\(?\s*['\"](private|protected|public|module_function)\b" app lib $(bundle show --paths)
```

**Fix:** call the visibility method directly (`private :bar`, or `private` outside the string).

#### GC Tuning Variables Renamed

**What Changed:**
`RUBY_HEAP_MIN_SLOTS` and `RUBY_FREE_MIN` are obsolete, and Ruby prints `RUBY_HEAP_MIN_SLOTS is obsolete. Use RUBY_GC_HEAP_INIT_SLOTS instead.` at every start. Production environments tuned for 1.9/2.0 carry them in their deploy configuration.

**Detection:**
```bash
grep -rnE "RUBY_(HEAP_MIN_SLOTS|FREE_MIN)" . --include=*.yml --include=*.env --include=Dockerfile --include=*.sh
```
Check the deploy configuration too.

**Fix:** `RUBY_GC_HEAP_INIT_SLOTS` and `RUBY_GC_HEAP_FREE_SLOTS`; re-measure, since 2.1's generational GC changes what helps.

#### `curses` Removed; `$SAFE = 4` Raises

**What Changed:**
`require "curses"` raises `LoadError` (it is the `curses` gem now), and `$SAFE = 4` raises `ArgumentError: $SAFE=4 is obsolete`.

### 🟢 LOW PRIORITY

#### `Hash#reject` on a Subclass Warns

**What Changed:**
2.1 warns when `reject` is called on a `Hash` subclass instance; from 2.2 it returns a plain `Hash` (see `version-guides/upgrade-2.1-to-2.2.md`).

#### Singleton Classes in `ancestors`

**What Changed:**
`Foo.singleton_class.ancestors` starts with the singleton classes (`[#<Class:Foo>, #<Class:Object>, ...]`) instead of `[Class, Module, ...]`. Code that walks ancestors to find a class can see more entries.

#### Required Keyword Arguments and New Literals (Additive)

**What Changed:**
`def m(key:)` (required keywords), `42r` and `3i` literals, and `def` returning the method name as a symbol.

---

## What to Check Before Bumping

1. Grep the bundle for `eval` strings that set visibility.
2. Grep the deploy configuration for the old GC variables.

## Common Issues (Quick Reference)

| Symptom | See |
|---------|-----|
| A method that was private is public (or `NoMethodError: private method` the other way) | "`private` Inside `eval` No Longer Leaks Out": call `private` directly |
| `warning: RUBY_HEAP_MIN_SLOTS is obsolete` at every start | "GC Tuning Variables Renamed": `RUBY_GC_HEAP_INIT_SLOTS` |
| `LoadError: cannot load such file -- curses` | "`curses` Removed; `$SAFE = 4` Raises": add the gem |
