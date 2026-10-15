# Legacy Gotchas

Gem-level breakages seen moving an app from Ruby 1.9.3 to 3.3, most on a Rails 3.2 (LTS) stack. Each one is a gem or pattern that many apps of that era share. Load it in Workflows 03, 05 and 06 when the app runs Ruby 2.x or older, or Rails 4.x or older. The Ruby-level changes are in each hop's guide; this file is the gems.

Entries marked *reproduced* were run in the official Docker image of the Ruby named; the others were seen in a real upgrade.

---

## Test stack

### rspec-core before 2.14: every spec fails on Ruby 2.3

**Symptom:** `private method 'fixture_path' called for #<RSpec::Core::Configuration>` (or any setting added with `add_setting`), in every spec file.

**Cause:** rspec-core 2.12 defines setting readers in a way that makes them private on Ruby 2.3. *Reproduced:* rspec-core 2.12.2's `add_setting` reader is public on 2.1 and 2.2 and private on 2.3; 2.14.8 is public on 2.3.

**Fix:** move to rspec 2.14 on the old Ruby, in its own commit, before the hop to 2.3.

### rspec-core 2.14 on Ruby 3.2+: `rspec` dies before loading anything

**Symptom:** `NoMethodError: undefined method 'exists?' for File:Class` from rspec-core's own files.

**Cause:** rspec-core 2.14 calls `File.exists?` (removed in 3.2) while it boots, before `spec_helper` or any shim the app loads.

**Fix:** a binstub that loads the shim first, then rspec:
```ruby
#!/usr/bin/env ruby
# bin/rspec
require "bundler/setup"
require "ruby3_backward_compatibility/compatibility/file" if RUBY_VERSION >= "3.2"
load Gem.bin_path("rspec-core", "rspec")
```
Run specs with `bin/rspec`, not `rspec`.

### minitest and test-unit leave the standard library (Ruby 2.2)

**Symptom:** `cannot load such file -- test/unit` under Bundler, or a Rails 3.2 test helper failing against minitest 5.

**Cause:** from 2.2 both are bundled gems (minitest 5, test-unit 3), so under Bundler they need Gemfile entries, and minitest 5 is not the minitest 4 API that Rails 3.2-era test helpers expect.

**Fix:**
```ruby
group :test do
  gem "minitest", "~> 4.7"
  gem "test-unit", ">= 3.0", "< 3.7.1"
end
```

The upper bound matters while the app still runs 1.9.3, where these entries should land first: test-unit 3.7.1 and later use `__dir__` in `lib/test-unit.rb`, which is the file `Bundler.require` loads for `gem "test-unit"`, so the app dies with `undefined local variable or method '__dir__' for Test::Unit:Module`. *Reproduced:* 3.6.9 and 3.7.0 load on 1.9.3, 3.7.1 to 3.7.8 fail, and `require "test/unit"` works with all of them, which hides it in a quick check. Lift the bound once 1.9.3 is gone.

### capybara 2.0.x: `Capybara::Result` does not parse on Ruby 2.7+

**Symptom:** `SyntaxError: circular argument reference - count` from `capybara/result.rb`, but only when a spec calls `all` or `find` (the file is autoloaded), so a suite without feature specs never sees it.

**Cause:** `def declension(singular, plural, count=count)`. Since 2.2 the default refers to the parameter itself (`nil`, with a warning); since 2.7 it is a syntax error. *Reproduced:* `ruby -c capybara-2.0.1/lib/capybara/result.rb` fails on 2.7.

**Fix:** capybara 2.1.0 or later (*reproduced:* its `result.rb` parses on 2.7; 2.0.3 does not). Until then, a spec that calls `all` makes the gate catch it.

### rake 12 renamed `last_comment`

**Symptom:** `undefined method 'last_comment'` from rspec-core 2.x's rake task after moving to rake 12 (needed for Ruby 2.7: older rake warns about `Object#=~`).

**Fix:** alias it in the `Rakefile`, before the tasks load:
```ruby
unless Rake::Application.method_defined?(:last_comment)
  Rake::Application.send(:alias_method, :last_comment, :last_description)
end
```

---

## Native extensions

### Gems that use C APIs Ruby removed

| Gem | Fails on | Error | First release that builds |
|---|---|---|---|
| `mysql2` 0.3.12b5 | 2.2+ (`TRAP_BEG` removed, see the 2.2 NEWS) | `'TRAP_BEG' undeclared` | 0.3.21 builds on 2.2 and 2.3 (*reproduced*) |
| `eventmachine` 1.0.0 to 1.0.3 (through `thin`) | 2.2+ (`rb_thread_select` removed) | `'rb_thread_select' was not declared` | 1.0.4 builds on 2.2 (*reproduced*) |
| `json` 1.8.3 | 2.4+ (`rb_cFixnum` removed with the Integer unification) | `'rb_cFixnum' undeclared` | 1.8.6 builds on 2.4 (*reproduced*) |
| `bigdecimal` 1.3.5 | 3.2+ | `Failed to build gem native extension` | builds on 2.7 and 3.1 (*reproduced*) |

When a gem pins one of these exactly (`kt-paperclip` 4.4.0 pins `bigdecimal = 1.3.5`), that pin is the real blocker.

### therubyracer / libv8 do not build on Ruby 3

**Symptom:** `bundle install` fails building `libv8`, whose setup YAML Psych 4 rejects.

**Fix:** drop the JavaScript runtime when nothing needs it at runtime. If it only compiles LESS or CoffeeScript assets, commit their compiled output (a `.css.erb` that keeps `asset_path` for URLs, a `.js` file), remove the compilers, and diff the production asset build before and after: it should match byte for byte, apart from minifier differences.

---

## Gems whose upgrade changes behavior

### i18n 0.6 cannot load locale files with aliases under Psych 4 (Ruby 3.1)

**Symptom:** `Psych::BadAlias` while loading `config/locales/*.yml`.

**The trap:** moving i18n to 1.x fixes it, but any gem that caps `i18n ~> 0.5` moves too. In one app, the i18n bump silently took a payment gem from 1.43 to 1.78, across releases that changed its gateway code. Nothing failed; only a diff of every version in `Gemfile.lock` showed it.

**Fix:** keep i18n 0.6 and patch its loader the way i18n 1.8 did, in an initializer with a spec:
```ruby
module I18nPsych4LoadYml
  protected

  def load_yml(filename)
    YAML.respond_to?(:unsafe_load_file) ? YAML.unsafe_load_file(filename) : YAML.load_file(filename)
  rescue TypeError, ScriptError, StandardError => e
    raise I18n::InvalidLocaleData.new(filename, e.inspect)
  end
end
I18n::Backend::Base.send(:prepend, I18nPsych4LoadYml)
```
Prepend to `I18n::Backend::Base`, not `Simple`, so every backend gets it.

### will_paginate 3.3 on Rails 3.2: pagination labels lose their translations

**Cause:** will_paginate 3.3 (needed to stop `Fixnum` warnings) adds its locale file in `ActiveSupport.on_load(:i18n)`, a hook Rails 3.2 never runs.

**Fix:** in an initializer, `I18n.load_path.concat(WillPaginate::I18n.load_path)`, and a helper spec that pins the "Previous"/"Next" labels.

### simple-navigation 3.13+ escapes item names

**Symptom:** HTML in a menu item name (an icon, a caret) shows as text. 3.12 instead warns on every boot.

**Fix:** move to 3.14 with `SimpleNavigation.config.consider_item_names_as_safe = true` in the initializer, then diff the rendered menu HTML.

### Unpinned gems jump major versions

Unpinned, `redis` and `thin` jumped to 5.x and 2.x when only a `Fixnum` fix was wanted. Pin each bump to the oldest release that fixes the problem (`redis` 3.3.5, `thin` 1.8.2), and diff the lockfile.

---

## Old code that must stay

### A gem nobody maintains, with a gemspec that breaks Bundler

**Symptom:** on Ruby 3.2+, `bundle install` fails before installing anything, inside a gem's `.gemspec` (`File.exists?`). Bundler evaluates gemspecs of git and path gems before any app code, so no shim can help.

**Fix:** vendor the gem at the exact commit the app pins, in two commits: an untouched copy, then the patches. Keep a `VENDORED.md` next to it listing each patch and why, so `git diff <copy commit> -- vendor/gems/<name>` is the patch set for a future fork. Point the Gemfile at it with `path:`.

### aws-sdk v1 signs S3 requests with `URI.escape` (Ruby 3.0)

**Cause:** aws-sdk v1 is the last line for old attachment gems, and its S3 signer calls `URI.escape`.

**Fix:** prepend a module that escapes with `URI::RFC2396_Parser.new.escape`, the same algorithm. Pin it two ways: a spec with signatures produced by the gem's own code on the old Ruby, and a boot-time check that raises if the gem is not the exact version the copied method came from.

### Rails 3.2 (LTS) on Ruby 3: `ruby3-backward-compatibility`

Rails 3.2 LTS does not boot on Ruby 3 without the `ruby3-backward-compatibility` gem, which restores `Fixnum`, `URI.escape`, `File.exists?` and the old `safe_load` arguments. `YAML.load` stays safe, so Psych 4 still applies.

### A keyword warning that is not a bug

On 2.7, a gem may warn about passing a hash as keywords while already switching to `**options` on `RUBY_VERSION >= "3"` (Rails 3.2 LTS's Rack handler does, for Thin). Before fixing a gem-side keyword warning, read the call site, then confirm on 3.x that the code path runs.
