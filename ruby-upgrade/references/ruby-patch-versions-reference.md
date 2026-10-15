# Ruby Patch Versions

How to find the latest patch of a Ruby minor.

---

## Why This Matters For an Upgrade, Specifically

See `workflows/00-verify-latest-patch-workflow.md`, "Why latest patch, specifically": land the patch bump as its own change so the minor hop starts from a Ruby with every fix of its line. Do not count on a later patch to warn about more of the next minor's removals; the workflow lists what was checked.

---

## How to Check

```bash
# If using asdf with the ruby plugin:
asdf list all ruby | grep "^3\.2\."

# If using rbenv:
rbenv install -l | grep "^3\.2\."

# Directly against the official release list:
curl -s https://www.ruby-lang.org/en/downloads/releases/ | grep -oE "Ruby 3\.2\.[0-9]+" | sort -V | tail -1
```

Compare against `.ruby-version` or the Gemfile's `ruby "X.Y.Z"` line.

---

## Latest Patch by Minor (re-check against the sources above)

| Minor | Latest patch (checked 2026-10-15) | End of life |
|-------|------|-------------|
| 2.6 | 2.6.10 | 2022-04-12 |
| 2.7 | 2.7.8 | 2023-03-31 |
| 3.0 | 3.0.7 | 2024-04-23 |
| 3.1 | 3.1.7 | 2025-03-26 |
| 3.2 | 3.2.11 | 2026-04-01 |
| 3.3 | 3.3.12 | 2027-03-31 (expected, security maintenance) |
| 3.4 | 3.4.11 | not announced |
| 4.0 | 4.0.7 | not announced |

Sources: the [releases](https://www.ruby-lang.org/en/downloads/releases/) and [branches](https://www.ruby-lang.org/en/downloads/branches/) pages on ruby-lang.org.

This table is a starting point, not a source of truth — Ruby ships patch releases on an as-needed basis (security fixes especially), so treat any row here as potentially stale by the time you read it. Always confirm with one of the commands above before pinning a version.

If the app is on an EOL minor already, the patch-freshness check still applies (there may be a final patch you're missing), but the real priority is the minor hop itself — EOL means no further security patches will ever ship for that minor, regardless of which patch you're on within it.

---

## What To Do If Behind

1. Bump `.ruby-version` and the Gemfile's `ruby` directive to the latest patch of the *current* minor (not the target minor yet).
2. Bump the Dockerfile's base image tag, if any (`ruby:2.7.2` → `ruby:2.7.8`), and re-check whether the new image changed its underlying OS base — a Ruby patch bump does not usually change the OS base, but it's a cheap check.
3. Run the full test suite.
4. Ship the patch bump as its own deploy before starting the minor hop (Workflow 01).
