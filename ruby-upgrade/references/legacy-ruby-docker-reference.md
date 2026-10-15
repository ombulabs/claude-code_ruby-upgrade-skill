# Legacy Ruby in Docker

How to get each old Ruby running so a hop can be verified in a container. Load it when the app runs on Ruby 2.6 or older, or when the base image has to change during a hop.

---

## Official images stop at 2.1

The official `ruby:1.9.x` and `ruby:2.0.x` images were published with the old v1 manifest format, and Docker with containerd 2.1 or later refuses them: `media type "application/vnd.docker.distribution.manifest.v1+prettyjws" is no longer supported`. Build those Rubies from source on an old Debian base. `ruby:2.1` and later still pull; on Apple Silicon the oldest ones run as `linux/amd64` under emulation.

## Match the base image's OpenSSL to the Ruby

Ruby's `openssl` extension builds only against the OpenSSL versions it knows, and the base OS decides which one you get.

| Ruby | OpenSSL it builds against | A base that has it |
|---|---|---|
| 1.9.3 to 2.3 | 1.0.x (1.1 support arrived with the openssl gem 2.0, in Ruby 2.4) | Debian jessie, or stretch with `libssl1.0-dev` (the official `ruby:2.3` image: OpenSSL 1.0.2) |
| 2.4 to 3.0 | 1.0.1 to 1.1.x (3.0 support arrived with the openssl gem 3.0, in Ruby 3.1) | Debian buster, bullseye (the official `ruby:2.4` to `ruby:3.0` images: OpenSSL 1.1.1) |
| 3.1 and later | 1.0.2 or later, including 3.x | Debian bookworm, Ubuntu 24.04 (the official `ruby:3.1` image: OpenSSL 3.0) |

So the base OS moves at fixed points during a long upgrade: an app on 1.9.3 can stay on jessie up to 2.3 (2.5 also builds there, against jessie's 1.0.1), must leave OpenSSL 3 aside until Ruby 3.1, and can reach a current OS only from 3.1. Move the base in its own commit, verified on the *old* Ruby, so a failure points at the OS and not at the Ruby.

EOL Debian releases live in the `debian/eol` images (`debian/eol:jessie`, `debian/eol:bullseye`, ...), whose apt sources already point at the Debian archive.

Ruby 3.2 and later also need the system `libyaml` (`libyaml-dev`) to build Psych; see "Ruby Builds Need the System `libyaml`" in `version-guides/upgrade-3.1-to-3.2.md`.

## Install the Bundler and RubyGems the Ruby can run

Each Bundler and RubyGems release declares the oldest Ruby it runs on. Pin both in the image, per hop:

| Ruby | Newest Bundler | Newest RubyGems |
|---|---|---|
| 1.9.3 to 2.2 | 1.17.3 | 2.7.11 |
| 2.3 to 2.5 | 2.3.27 | 3.3.27 |
| 2.6, 2.7 | 2.4.22 | 3.4.22 |
| 3.0 | 2.5.x | 3.5.x |
| 3.1 | 2.6.x | 3.6.x |

Newest is not always best on an old Ruby. Seen in a real upgrade on Ruby 2.7: Bundler 1.16 ran out of memory resolving a large Rails 3.2 Gemfile (1.17.3 resolved it), and RubyGems 2.7 deadlocked (the RubyGems 3.1 that Ruby 2.7 ships worked).

Bundler 2.4.22 is the one release line that runs on both 2.6/2.7 and 3.x, so it is a good bridge for the hop to 3.x: move to it on the old Ruby first, with no gem versions changing, then bump Ruby. Bundler 2.5 or later is needed on 3.3 for the bundled-gem warnings (see `version-guides/upgrade-3.2-to-3.3.md`).

## One image and one gem volume per hop

- Tag the image by Ruby and base (`app-dev:ruby-2.7-bullseye`), so each hop's branch builds its own image and the main stack keeps the current one.
- Give each Ruby a fresh gem volume. Native gems compiled for one Ruby do not load on another, and a shared volume mixes them.
- With git worktrees, one worktree per hop gives each its own compose project, gem volume and database.
