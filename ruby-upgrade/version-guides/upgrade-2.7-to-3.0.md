# Ruby 2.7 → 3.0

**Difficulty:** Hard. The single largest breaking-change surface in recent Ruby history — 3.0 was explicitly designed as the payoff for 2.7's deprecation-warning campaign.

## Headline Change: Keyword Argument / Positional Hash Separation

Before 3.0, a method defined with keyword arguments could still be called with a trailing positional hash, and Ruby would implicitly convert it. 3.0 removes the implicit conversion entirely.

```ruby
# Method definition
def connect(host, port: 80); end

# 2.7: works, with a deprecation warning
connect("example.com", { port: 443 })

# 3.0: raises ArgumentError (wrong number of arguments)
connect("example.com", { port: 443 })

# Fix: use double-splat to make the keyword intent explicit
connect("example.com", **{ port: 443 })
# or, more commonly, just pass keywords directly:
connect("example.com", port: 443)
```

This is usually the largest single volume of warnings/failures on any codebase that hasn't been swept — see `references/deprecation-warnings-reference.md` for how to surface every call site before bumping.

## `Proc.new` With No Block Removed

```ruby
# 2.7: implicitly captures the block passed to the enclosing method
def make_proc
  Proc.new
end

# 3.0: raises ArgumentError: tried to create Proc object without a block
```

**Fix:** pass the block explicitly.

```ruby
def make_proc(&block)
  Proc.new(&block)
end
```

Real-world impact: this shows up inside gems, not just app code — see `references/known-gotchas-reference.md`'s `aws-sdk` v2 entry. The gem's own `required_ruby_version` won't flag it; only a boot smoke test will.

## `$SAFE` Becomes a Normal Global; Taint Methods Only Warn

`$SAFE` is now a normal global variable with no special behavior: assigning it does nothing and raises nothing. `Object#taint`, `#untaint`, `#trust` and `#untrust` have done nothing since 2.7; 3.0 starts warning about them (under `-W:deprecated`), and 3.2 removes them (see `version-guides/upgrade-3.1-to-3.2.md`).

## `URI.escape` / `URI.unescape` Removed

Deprecated for years, fully removed in 3.0. Very common in old, unmaintained gems doing manual URL construction.

```ruby
# 2.x: worked with a deprecation warning (not always emitted via -W:deprecated, see below)
URI.escape("some string")

# 3.0: NoMethodError
```

**Fix:** use `URI::RFC2396_Parser` / `ERB::Util.url_encode`, or find a maintained fork of whatever gem calls it — see `references/known-gotchas-reference.md`'s `paperclip` → `kt-paperclip` example. **Detection note:** this specific removal did not consistently emit a `-W:deprecated`-category warning across all 2.7 patches — grep gem source directly (`grep -rn "URI.escape\|URI.unescape"` across `vendor/bundle` or the gem install path) rather than relying solely on the deprecation sweep.

## Stdlib Libraries Leave or Become Gems

- **Removed from Ruby:** `webrick` and `sdbm` (stdlib), `net-telnet` and `xmlrpc` (bundled gems). Code that requires them needs the gem in the Gemfile. `webrick` is the one apps hit: anything that serves through it (`rails server` without Puma or Thin, `rack` handlers, test helpers) fails with `cannot load such file -- webrick`.
- **Become bundled gems:** `rexml` and `rss`. Installed with Ruby, but under Bundler they load only if the Gemfile (or a dependency's gemspec) lists them, so add `gem "rexml"` when the app or an old gem requires it.
- **Promoted to default gems:** many libraries (`English`, `set`, `time`, `open-uri`, `net-http` and others). This changes nothing under Bundler: they still load without a Gemfile entry.

## `Hash#each` Always Yields a 2-Element Array

`Hash#each` now consistently yields one `[key, value]` array. A block with `|k, v|` still destructures it, but a lambda with two required parameters no longer does: `hash.each(&->(k, v) { })` raises `ArgumentError: wrong number of arguments (given 1, expected 2)`. Grep for `each(&` and `each_pair(&` passing a lambda or a `method(...)` object.

## `open-uri` No Longer Redefines `Kernel#open`

Requiring `open-uri` used to make `open("https://...")` fetch the URL. From 3.0 it does not: `Kernel#open` treats the string as a file path and raises `Errno::ENOENT (No such file or directory @ rb_sysopen - https://...)`. Ruby 2.7 warned (`calling URI.open via Kernel#open is deprecated`). Use `URI.parse(url).open`; see `references/known-gotchas-reference.md` for why that form, not `URI.open(string)`.

## `lambda` Without a Literal Block Warns

`lambda(&some_proc)` returns the proc unchanged (not a lambda) and warns under `-W:deprecated` from 3.0. It raises `ArgumentError` from 3.3.

## Pattern Matching Stabilizes

`case/in` pattern matching, experimental in 2.7 (with a warning on every use), is no longer experimental in 3.0 — the warning goes away, no code changes needed, but worth knowing the syntax is now considered stable if the app adopted it early.

## What to Check Before Bumping

1. Run the deprecation sweep (`references/deprecation-warnings-reference.md`) — this hop has by far the highest warning-to-fix ratio of any Ruby hop in recent history; budget real time.
2. Grep gem sources directly for `URI.escape`/`URI.unescape` (the detection gap noted above).
3. Audit the Gemfile for `aws-sdk` v2 (`gem "aws-sdk", "~> 2"`) and any similarly old, single-maintainer gems doing low-level metaprogramming — these are the most likely to hit `Proc.new` or similar removed-API issues at boot.
