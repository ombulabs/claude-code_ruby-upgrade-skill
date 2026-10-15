# Ruby 3.0 → 3.1

**Difficulty:** Medium. Much smaller surface than 2.7→3.0 — mostly stdlib packaging changes and edge-case behavior tightening, not a headline syntax break.

## Psych 4: `YAML.load` Becomes `safe_load`

Ruby 3.1 ships Psych 4, where `YAML.load` and `YAML.load_file` only accept basic types. A `Date`, a `Time`, a custom class or an alias (`<<: *default`) now raises `Psych::DisallowedClass` or `Psych::BadAlias` (symbols still load). This breaks apps and old gems that read YAML with classes or aliases in it: serialized columns, fixtures, i18n files, `database.yml` with aliases on old Rails.

**Fix:** where the YAML is trusted, call `YAML.unsafe_load` / `YAML.unsafe_load_file`, or pass `permitted_classes:` / `aliases: true` to `safe_load`. For a gem that calls `YAML.load` and has no fixed release, patch the one call site (see `references/known-gotchas-reference.md`). Grep: `grep -rnE "YAML\.(load|load_file)\b|Psych\.load\b" app lib config`.

## More Stdlib Libraries Become Bundled Gems

`net-ftp`, `net-imap`, `net-pop`, `net-smtp`, `matrix`, `prime` and `debug` move from default gems to bundled gems: installed with Ruby, but under Bundler they load only if the Gemfile or a dependency's gemspec lists them. `net-smtp` is the one apps hit: the `mail` gem declares `net-smtp`, `net-imap` and `net-pop` only from 2.8.0, so mail delivery on an older `mail` fails with `cannot load such file -- net/smtp`.
**Symptom:** `LoadError: cannot load such file -- net/smtp` (or similar) in code that calls these libraries directly without an explicit `require`, if nothing else in the dependency chain happened to require it first.

**Fix:** add the explicit `require` (and a `Gemfile` entry if the library isn't already pulled in transitively by something you depend on).

## `Struct#initialize` With Only Keyword Arguments Warns

A Struct created without `keyword_init: true` and called with only keyword arguments (`Point.new(x: 1, y: 2)`) treats them as one positional hash, and 3.1 warns that this changes in 3.2. In 3.2 those keywords fill the members. Fix the call sites the warning names: pass a hash literal (`Point.new({x: 1, y: 2})`) to keep the old meaning, or declare `keyword_init: true`.

## Hash and Keyword Value Omission (Additive)

`{x:, y:}` and `call(x:)` are shorthand for `{x: x, y: y}` and `call(x: x)`. Nothing breaks; only relevant once the codebase targets 3.1+.

## What to Check Before Bumping

1. Run the deprecation sweep — smaller volume than 2.7→3.0, but still worth doing every hop, not just the big ones.
2. Grep for `YAML.load` / `YAML.load_file` (Psych 4) and for direct `require "net/smtp"`-style usage of the libraries that became bundled gems.
3. This is generally a low-drama hop; most of the real risk on a typical Rails app comes from *gem* compatibility with 3.1 rather than app code itself — lean on the boot smoke test (Workflow 05) more than an exhaustive code grep here.
