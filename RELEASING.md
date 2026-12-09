# Releasing

The skill uses [semantic versioning](https://semver.org/spec/v2.0.0.html). A release is a git tag `vX.Y.Z` and a GitHub release, both created by CI. Your only step is the version bump.

## Why the bump matters

Claude Code decides whether an installed plugin is stale from `version` in `.claude-plugin/plugin.json`. From the [plugin loading docs](https://code.claude.com/docs/en/plugins/loading): a manifest that pins a version "keeps every user on the cached copy until its author changes the string, however many commits they push." A skill change merged without a bump reaches nobody who already installed the plugin.

## How it works

1. **In your PR**, change the skill and bump `version` in `.claude-plugin/plugin.json` (`X.Y.Z`, no `v`).
2. **CI checks the bump** (`.github/workflows/release.yml`, which runs `bin/check-version-bump`). If anything under `ruby-upgrade/` or `.claude-plugin/` changed since the last release tag and the version did not move past it, the check fails. Changes to the README, `evals/`, `bin/`, CLAUDE.md or CI need no bump.
3. **On merge to `main`**, CI creates the tag `vX.Y.Z` and a GitHub release with notes generated from the merged PRs. A merge that does not bump the version releases nothing.
4. **The marketplace follows.** The plan is for a scheduled job in [`ombulabs/claude-skills`](https://github.com/ombulabs/claude-skills) to point this plugin's entry at the latest release tag, so users get it on `/plugin marketplace update ombulabs-ai`. Until that lands, the plugin is not listed in the marketplace (its sync job follows `main` SHAs and does not include this repo) and is installed by hand as the README shows.

Pushing skill changes straight to `main` without a bump makes the Release workflow fail on `main`, so the miss shows up as a red check instead of a silent stale release.

## Which bump

The skill has no API, so the contract is how it is invoked and what it tells the agent to do.

| Bump | Meaning | Examples |
|------|---------|----------|
| MAJOR | Breaking change to how the skill is invoked or structured | renaming the skill, reshaping the workflow sequence so an earlier plan no longer applies |
| MINOR | New coverage or capability | a new version guide, a new workflow or script |
| PATCH | Corrections and wording | a fixed guide entry, a new gotcha, a clarified step |

While the version is `0.x`, breaking changes go in a MINOR bump.

## Checking a release shipped

Once the plugin is listed in the marketplace and the sync job has run, in a scratch directory:

```
/plugin marketplace update ombulabs-ai
/plugin install ruby-upgrade@ombulabs-ai
```

The installed version should match the tag. A previous version means the cache did not invalidate, which almost always means the bump was missed.

Do not also set `version` in the marketplace entry: `plugin.json` wins, so a second version there only misleads.
