# Workflow 00: Verify Latest Patch

**Purpose:** Get the app onto the latest patch of its *current* Ruby minor, as its own small change, before any minor hop. The minor hop then starts from a Ruby with every fix of its line, and none of its failures can come from a patch bump made at the same time.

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

- **One cause per change.** A patch bump is low risk but not zero (each one changes default gem versions, and 2.7.2 changed a default, see below). Landing it alone means the minor hop's failures all come from the minor hop.
- **The line's own fixes.** Bugs fixed in the current minor's later patches, including in its default gems, would otherwise show up as noise in Workflows 01 and 02.
- **EOL lines get no more patches.** On an EOL minor this check is quick: the latest patch is final, and the hop itself is the priority.

Do not expect a later patch to warn about more of the next minor's removals: checked against Ruby's own `lib/bundled_gems.rb`, the list of default gems that warn before leaving the defaults names the same gems in 3.4.1 and 3.4.11, and in 3.3.12 the same as in 3.3.0 minus `racc`, which 3.3.0 listed by mistake (it had already left the defaults in 3.3). The one patch-level change that matters for the sweep runs the other way: 2.7.0 and 2.7.1 print deprecation warnings by default, 2.7.2 and later do not, so Workflow 02 always turns them on explicitly (`-W:deprecated`).
