# Project conventions for Claude

This file captures the conventions to follow when working in this repo. They match the companion [rails-upgrade skill](https://github.com/ombulabs/claude-code_rails-upgrade-skill) wherever the two skills overlap, so the same people can edit both the same way.

## Repository tooling

- `bin/lint-skill` checks the skill's consistency: paths in prose exist, no file is orphaned, `SKILL.md` lists exactly the files on disk, workflows are numbered `00..NN` without gaps and open with the shared header, `Step N` headers run `1..N`, the version-guide chain has no gaps, and guide entries are not numbered or referenced by number. Run it before every commit; CI runs it too. Plain Ruby, no gems.

## Open source: no client names

This skill is public. Its lessons come from real upgrades of client apps, and they go in only as generic findings: no client, company or application name, no app-specific model, table or route names, no internal URLs. Not in files, examples, commit messages or branch names. Describe the source as "a Rails 3.2 app" or "a production app". Before each commit, grep the diff and the message for the names of the apps the lesson came from.

## No CHANGELOG

The repo has no changelog file. The history is git: every commit explains why in its body, and that is where the provenance of a rule goes, not the workflow or guide that states the rule.

## Workflows and references (`ruby-upgrade/workflows/`, `ruby-upgrade/references/`)

The skill follows the progressive-disclosure practice from the skill-creator skill and the [Agent Skills specification](https://agentskills.io/specification): `SKILL.md` is the short entry point, procedures live in `workflows/`, on-demand material lives in `references/`.

- **Workflow**: one numbered unit of a hop, one file, `workflows/NN-name-workflow.md`. The number is the position in the hop, zero-padded so the listing sorts. `SKILL.md`'s workflow index lists every one in order.
- **Step**: a `Step N` header inside a workflow file. Flat integers only, no `4.5`, no `2a`. A sub-step is either two sequential steps or a conditional branch (`### A.` / `### B.`).
- **Reference**: anything loaded on demand (lookup tables, playbooks, conditional branches), `references/name-reference.md`. Every reference is listed in `SKILL.md` under Reference Materials with a "load when" hint.

Every workflow file opens with the same header, in this order: numbered title (`# Workflow NN: Name`), `**Purpose:**`, `**When to use:**`, `## Inputs` (artifacts handed forward by earlier workflows, nouns), `## Outputs` (artifacts this workflow hands forward, nouns), `## Gates (must be true before the next workflow that runs)` (boolean stop conditions, predicates), then its Steps. Inputs and Gates never repeat the same fact, and a gate lives only in its workflow's `## Gates`, never repeated in `SKILL.md` or the body.

Refer to a whole workflow as "Workflow NN". Refer to a step as the file path plus the step (`workflows/01-run-test-suite-workflow.md` Step 4), never as a bare "Step N". Inserting a workflow mid-hop renumbers every later file and its inbound links; `bin/lint-skill` catches every stale path.

## Version guides (`ruby-upgrade/version-guides/*.md`)

- One guide per hop, `upgrade-<FROM>-to-<TO>.md`, and the chain has no gaps.
- **No "Difficulty" or "Estimated Time" in the header.** They depend on the app and drift. Keep the header to the title and the sources line.
- **Base every claim on primary sources:** the release's `NEWS.md` (`https://github.com/ruby/ruby/blob/v3_2_0/NEWS.md`, one per release), the ruby-lang.org release announcement, and the "Gemified in" pages of [stdgems.org](https://stdgems.org) for when a library became a default or bundled gem. A removal's version is the version where it raises, not where it was first deprecated: check the NEWS of the release, not a blog summary.
- Organize changes under 🔴 HIGH / 🟡 MEDIUM / 🟢 LOW priority sections (see below).
- Each entry has "What Changed", a way to detect it (a `grep` command, or "none" with why), and a BEFORE/AFTER fix.
- Every guide ends with a `## Common Issues (Quick Reference)` table: one row per symptom (the exact error string or observable behavior), pointing at the quoted entry heading plus a few-word hint. No fix bodies in the table.
- **Do not number entries.** Headings are `#### Title`, never `#### 3. Title`. Cross-reference an entry by its heading text in quotes, never by number. `bin/lint-skill` enforces both.

## Assigning priority (🔴 HIGH / 🟡 MEDIUM / 🟢 LOW)

Assign by blast radius and reversibility, not by how much code usually changes.

- 🔴 **HIGH**: prevents boot, `bundle install` or the suite from starting (a removed method most apps call, a default gem that left the defaults and a dependency still requires); raises in typical code paths; or silently wrong behavior with production impact (YAML loading that now refuses classes, string encoding changes that corrupt data). If the hop cannot land without it, it is HIGH.
- 🟡 **MEDIUM**: affects many apps but not all (a stdlib library that became a bundled gem, a keyword-argument edge case), or a behavior change in a common API with known edge-case breakage.
- 🟢 **LOW**: additive features (`Data.define`, the `it` parameter), new warnings for a later removal, tooling and performance (YJIT).

When unsure: would a typical app's suite fail to run after the bump without this fix? HIGH. Would it run but hit a blocker on the next hop for a noticeable class of apps? MEDIUM. Otherwise LOW.

## Scripts (`ruby-upgrade/scripts/`)

Scripts the skill runs inside the user's app run with the app's Ruby, which may be very old. Keep them stdlib only, and compatible with the oldest Ruby the version guides cover: no `&.`, no `<<~`, no keyword arguments with required keys, no `String#match?`, no `Array#sum`, no `then`. Prove compatibility by running the script's `--self-test` in that Ruby's Docker image, not by reading it. Read UTF-8 files with an explicit encoding: old images default to a US-ASCII locale.
