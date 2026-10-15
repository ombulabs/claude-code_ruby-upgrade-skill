# Multi-Hop Ruby Upgrade Strategy

Planning a Ruby upgrade that spans more than one minor version, and why the default is to not do that in a single hop.

---

## Default: One Minor at a Time

```
2.7 → 3.0 → 3.1 → 3.2 → 3.3 → 3.4
```

Each hop's own deprecation-warning sweep (Workflow 02) is what surfaces the *next* hop's removals ahead of time, on a Ruby that still runs the old code path so the fix can be verified incrementally. Collapsing several hops into one means several minors' worth of removals surface simultaneously, with no way to tell which removal caused which failure without bisecting the bump itself.

## When Multi-Hop Is the Right Call

Only when the user explicitly asks for it, and typically for one of:

- A small application with a thin dependency surface, where the risk of compound breakage is genuinely low.
- A spike, exercise, or throwaway environment, not a production system with real users.
- An app the user has already audited by other means (e.g. a very recent, thorough test-suite pass and manual review) and is knowingly accepting the risk to save time.

## Legacy Apps: Grouping End-of-Life Minors

An app on Ruby 1.9 or 2.x faces ten or more minors to 3.3, all of them end-of-life up to 3.2. One branch and one gate per minor is the safe default; grouping is acceptable when the user asks for it, with these rules:

- **Read every intermediate guide**, and end a group at any hop whose guide has a HIGH entry the app hits, so that change lands in a hop of its own.
- **End groups where the environment must change:** the OpenSSL line a Ruby builds against, the newest Bundler it can run, Psych 4 at 3.1 (see `references/legacy-ruby-docker-reference.md`).
- **One branch per group, stacked** on the previous group, so a failure points at one group, and each group passes the full gate (Workflows 05 and 06) before the next starts.

Example from a real upgrade of a Rails 3.2 app, five branches: 1.9.3 → 2.3 (rspec 2.14 had to move first) → 2.5 (still on the original base image and its OpenSSL 1.0.1) → 2.7 (the warning release for 3.0) → 3.1 (Psych 4; the base moved to OpenSSL 1.1, since Ruby 3.1 needs 1.0.2 or later) → 3.3 (the 3.4 warnings, which need Bundler 2.5; the base moved to a current OS with OpenSSL 3).

## How to Run a Multi-Hop Upgrade

1. **State the sequential default and what's being traded away.** Don't silently comply with a multi-hop request — confirm the user understands skipped hops mean skipped deprecation-warning coverage for the skipped minors.
2. **Plan the full hop sequence anyway**, even though you're executing it as one Gemfile change. Read every intermediate version's `version-guides/upgrade-X.Y-to-X.Z.md` file, not just the final target's — a removal from an intermediate minor is just as real as one from the final hop, and won't have its own guide once you skip past it.
3. **Run Workflow 02's deprecation sweep before bumping at all**, same as a single hop — it only catches what the *current* Ruby already warns about, which is a subset of everything that will actually break, but it's still real signal and costs nothing extra to run first.
4. **Bump straight to the final target version** (Gemfile, `.ruby-version`, Dockerfile), not through each intermediate version's Gemfile state — there's no benefit to briefly pinning an intermediate version you're not going to commit.
5. **Run Workflow 05's boot smoke test and expect compound failures.** A single stack trace may only reveal the *first* thing that broke; fixing it and re-running may reveal a second, third, and fourth issue in sequence, each hiding behind the previous one. Budget for several fix-and-retry cycles, not one.
6. **Run the full test suite and treat every new failure as potentially having a distinct root cause** — resist the urge to assume "it's probably the same issue as before" once multiple minors' worth of removals are in play at once.
7. **Land it and document the compound findings** — see Workflow 07 (`workflows/07-land-workflow.md`), and add anything new to `references/known-gotchas-reference.md` for the next multi-hop or single-hop project that hits the same thing.

## What Doesn't Change

Every other workflow still applies — latest-patch-first (Workflow 00), the suite baseline before starting (Workflow 01), the Gemfile audit (Workflow 03), and landing verification in a deploy-shaped environment (Workflow 07). Multi-hop changes *how much surfaces at once* in Workflows 02 and 05, not whether the surrounding steps are still required.
