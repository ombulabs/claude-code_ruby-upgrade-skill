# Ruby 3.3 → 3.4

**Difficulty:** Medium. The Prism parser becomes the default, which is a real behavior-surface change even though it's framed as an internal implementation detail — most code is unaffected, but parser-adjacent tooling and any code relying on old-parser-specific quirks needs checking.

## Prism Becomes the Default Parser

Ruby's default parser switches from the legacy `parse.y`-generated parser to Prism. For the overwhelming majority of application code, this is invisible — Prism parses standard Ruby syntax identically. The real exposure is:

1. **Gems or internal tools that introspect Ruby source directly** (via `Ripper`, `RubyVM::AbstractSyntaxTree`, or similar) may see different AST shapes under Prism than they did under the legacy parser. Check any such gem's changelog for explicit Prism-compatibility notes.
2. **Extremely obscure syntax edge cases** that the legacy parser accepted somewhat by accident (undocumented, ambiguous-but-tolerated constructs) may now raise a `SyntaxError` under Prism's stricter parsing. Rare in well-formed application code; more likely in old metaprogramming-heavy gems.

**How to check:** the boot smoke test (Workflow 05) and a full test-suite run are the practical way to catch this — there is no useful static grep for "syntax the old parser tolerated that the new one won't," since by definition it's whatever the old parser happened to accept.

## Twelve Default Gems Become Bundled Gems

`mutex_m`, `getoptlong`, `base64`, `bigdecimal`, `observer`, `abbrev`, `resolv-replace`, `rinda`, `drb`, `nkf`, `syslog` and `csv`. Under Bundler each loads only if the Gemfile or a gemspec lists it, so `require "csv"` (or an old gem's `require "bigdecimal"`) raises `LoadError` on boot. Ruby 3.3 warned about each one; add every gem those warnings named to the Gemfile, pinned to the line 3.3 ships if an old dependency needs it.

## Error Messages and `Hash#inspect` Change Format

Error messages and backtraces quote with a single quote instead of a backtick (`undefined method 'foo'`) and show the class before the method (`'Foo#bar'`). `Hash#inspect` prints `{user: 1}` for symbol keys and `{"user" => 1}` (with spaces) for others. Tests that assert on either text fail; grep the suite for the old forms (a backtick in an expected error message, `=>` with no spaces in an expected `inspect`).

## `it` Refers to the First Block Parameter

`[1, 2].map { it * 2 }` works. A method named `it` called with no arguments inside a block with no parameters now means the parameter instead; 3.3 warned about these.

## Mutating a String Literal Warns

In a file without the `frozen_string_literal` comment, mutating a string literal (`"a" << "b"`) emits a deprecation warning under `-W:deprecated`. Nothing breaks yet; the warnings name the call sites to fix (`+"a"` or `.dup`) before a future Ruby freezes literals by default.

## URI Defaults to an RFC 3986 Parser

`URI::DEFAULT_PARSER` is now `URI::RFC3986_Parser`, so a URI the RFC 2396 parser accepted can parse differently. Code that depends on the old parsing can use `URI::RFC2396_Parser.new` explicitly.

## What to Check Before Bumping

1. Run the deprecation sweep as usual.
2. If any gem in the dependency tree does source introspection (linters, code-generation gems, documentation generators run as part of the build), check its changelog for Prism-related notes before assuming it's a no-op.
3. Lean more heavily on the boot smoke test and full suite run for this hop than on any static check — Prism's behavior differences are, by nature, not something you can reliably grep for in advance.
