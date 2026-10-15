# Ruby 3.2 → 3.3

**Difficulty:** Easy-Medium. Groundwork release for the Prism parser transition (finished in 3.4) plus YJIT maturing toward broader production use — most changes are internal/performance-oriented rather than removals.

## `lambda` Without a Literal Block Raises

`lambda(&some_proc)` raises `ArgumentError: the lambda method requires a literal block`. It has warned under `-W:deprecated` since 3.0.

## `NoMethodError` Messages Change

The message no longer calls `#inspect` on the receiver: `undefined method 'foo' for nil:NilClass` becomes `undefined method 'foo' for nil`, and other receivers read `for an instance of ClassName`. Tests that assert on the exact message text fail. Grep: `grep -rnE "for nil:NilClass|undefined method" spec test`.

## `it` Without Arguments Warns

`it` is not a block parameter yet. 3.3 warns when a block with no parameters calls a method named `it` with no arguments, because 3.4 makes `it` the block's first parameter. RSpec's `it` takes arguments and a block, so specs do not warn.

## `racc` Becomes a Bundled Gem; `ext/readline` Retired

Under Bundler, `racc` loads only if the Gemfile or a gemspec lists it (old parsers generated with racc need it at runtime). `readline` is now `reline`; add `readline-ext` only if something requires the C extension.

## Warnings for 3.4's Bundled Gems

Ruby 3.3 warns when a default gem that becomes bundled in 3.4 is required without being in the Gemfile (`csv`, `base64`, `bigdecimal`, `mutex_m`, `observer`, `abbrev`, `getoptlong`, `drb`, `nkf`, `syslog`, `resolv-replace`, `rinda`). Add the ones it names to the Gemfile during this hop.

## Prism Parser Groundwork (Not Yet Default)

Ruby 3.3 ships Prism as a default gem (`require "prism"`), and `--parser=prism` exists for debugging only; the *default* parser switches in 3.4. This mostly matters to tooling authors (linters, LSP servers) rather than application code — no action needed for a typical app upgrade, but if the app has custom Ripper-based tooling or a gem that parses Ruby source directly, check whether that gem has a 3.3-compatible release.

## YJIT Becomes More Broadly Production-Viable

Performance-oriented change, not a breaking one. Worth evaluating enabling YJIT (`RUBYOPT="--yjit"` or `RUBY_YJIT_ENABLE=1` depending on how the app is deployed) as a follow-up optimization after the version bump lands, not as part of the bump itself — keep the two changes (version bump vs. JIT enablement) in separate deploys so a regression can be attributed to the right cause.

## What to Check Before Bumping

1. Run the deprecation sweep on 3.2: `lambda` without a literal block warned there.
2. Grep the suite for exact `NoMethodError` message assertions.
3. If the app has any gem or internal tool that parses Ruby source directly (not just runs it), check its compatibility with 3.3 specifically, ahead of the 3.4 default-parser switch.
4. As with 3.1→3.2, gem-level native-extension compatibility is usually the bigger practical risk than app-code breakage for this hop.
