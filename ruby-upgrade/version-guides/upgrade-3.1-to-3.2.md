# Ruby 3.1 → 3.2

**Difficulty:** Medium. Methods and constants deprecated since 2.7 and 3.0 are removed, and the breakage is mostly inside old gems.

## Deprecated Methods and Constants Removed

Everything 3.0 and 3.1 warned about is gone, and each one raises on the first call:

| Removed | Raises | Use instead |
|---|---|---|
| `File.exists?`, `Dir.exists?` | `NoMethodError` | `File.exist?`, `Dir.exist?` |
| `Kernel#=~` (on objects that are not `String`/`Regexp`) | `NoMethodError` | a nil check, or the specific type's `=~` |
| `taint`, `untaint`, `tainted?`, `trust`, `untrust`, `untrusted?` | `NoMethodError` | delete the call (they have done nothing since 2.7) |
| `Fixnum`, `Bignum` | `NameError` | `Integer` |
| `Random::DEFAULT` | `NameError` | `Random` (its class methods) |
| `Struct::Group`, `Struct::Passwd` | `NameError` | `Etc::Group`, `Etc::Passwd` |

These are the common boot breakers of this hop, mostly inside old gems: `File.exists?` and `Fixnum` are common in gems that have gone years without a release. Grep the bundle, not only the app: `grep -rnE "File\.exists\?|Dir\.exists\?|\bFixnum\b|\bBignum\b|\.taint\b|\.untaint\b" app lib config $(bundle show --paths)`.

## `Struct` Accepts Keyword Arguments Without `keyword_init`

`Point.new(x: 1, y: 2)` now fills the members instead of passing one hash to the first member. Call sites that 3.1 warned about change meaning silently.

## `Data.define` Added (Additive, No Migration Required)

A new, simpler immutable value-object primitive alongside `Struct`. Nothing existing breaks; only relevant if the team wants to start using it for new code.

```ruby
Point = Data.define(:x, :y)
p = Point.new(x: 1, y: 2)
```

## No Libraries Change Gem Status

3.2 moves no default gem to the bundled gems; the next batch is 3.3 (`racc`) and 3.4.

## What to Check Before Bumping

1. Run the deprecation sweep on 3.1: every removal above warned there under `-W:deprecated`.
2. Grep the app and the bundle for the removed methods and constants (command above); an old gem calling `File.exists?` fails at boot.
3. Boot smoke test coverage matters here: gems with native extensions need a release built for 3.2.
