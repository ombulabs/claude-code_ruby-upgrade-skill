# Workflow 00: Verify Latest Patch

**Purpose:** Get the app onto the latest patch of its *current* Ruby minor before any minor hop. For Ruby, the latest patch of a minor is where that minor's warnings about the *next* minor's removals accumulate, so an old patch makes Workflow 02's deprecation sweep look cleaner than it is.

**When to use:** MANDATORY PRE-STEP, before any other work. For a multi-hop upgrade, again at the start of every hop.

## Inputs

- `.ruby-version`, `.tool-versions`, the Gemfile's `ruby` directive, the `Dockerfile` base image (whichever exist)

## Outputs

- Exact current Ruby version (e.g. `2.7.2`)
- Latest patch of that minor (e.g. `2.7.8`)

## Gates (must be true before the next workflow that runs)

- The app runs on the latest patch of its current minor, and the suite result on that patch is recorded.

## Step 1: Read the exact current version

Read every pin listed under Inputs. If they disagree, the one the app actually runs on (the `Dockerfile` or CI image for a deployed app, `ruby -v` inside the app's environment otherwise) is the current version; record the disagreement for Workflow 07.

## Step 2: Find the latest patch of that minor

Read `references/ruby-patch-versions-reference.md`: it lists the latest patch per minor and how to check it against ruby-lang.org.

## Step 3: If the current version is behind the latest patch

- Tell the user: "Your app is on Ruby X.Y.Z but the latest patch is X.Y.W."
- Bump every pin to X.Y.W, rebuild the image if the app runs in Docker, and run the suite (Workflow 01's command).
- Treat the patch bump as its own small deploy, before the minor hop starts.

## Step 4: If the current version is the latest patch

Proceed to Workflow 01 (`workflows/01-run-test-suite-workflow.md`).

## Why latest patch, specifically

"Patches carry security and bug fixes" is true, but it holds for every app whether or not an upgrade is planned. The upgrade-specific reason is different: Ruby adds deprecation warnings for the next minor's removals during a minor's patch series, so a late `2.7.z` warns about more 3.0 removals than `2.7.0` did. Running Workflow 02 on an old patch can pass clean and still leave breakage for the target minor, because the warning that would have caught it was not in that patch yet.
