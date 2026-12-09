# Ruby Upgrade Assistant Skill

A Claude Code skill that helps you upgrade the Ruby version of an application, one minor version at a time, from Ruby 1.9.3 through 4.0.

## What Does This Skill Do?

The Ruby Upgrade Assistant walks an application through each Ruby hop (e.g. 3.1 → 3.2) and checks it at every stage:

- **Latest patch first**, so Ruby's own warnings about the next minor's removals are all visible
- **Deprecation sweep** on the current Ruby, with Ruby's silent deprecation warnings turned on
- **Gemfile audit** for gems that block the target Ruby, both the ones Bundler can see and the ones it cannot
- **Boot smoke test** on the target Ruby, to catch gems whose code calls something the new Ruby removed
- **Landing checklist**, so `.ruby-version`, the Gemfile, the Docker image and CI all agree

It follows a sequential strategy: one minor version per hop (2.7 → 3.0 → 3.1 → …), never skipping versions unless you explicitly ask for it.

For apps still on Ruby 1.9 or 2.x it also covers getting each old Ruby running in Docker (OpenSSL, Bundler and RubyGems per Ruby) and the gems of that era that break on each hop.

## Companion of rails-upgrade

This skill is the Ruby counterpart of the [rails-upgrade skill](https://github.com/ombulabs/claude-code_rails-upgrade-skill). Each works on its own. When an app needs both (each Rails version has a Ruby floor, and an old Rails caps the Ruby it can run on), use them together and land each Ruby hop and each Rails hop as its own change.

## How to Use This Skill

### Installation

**Manual install:**

```bash
git clone https://github.com/ombulabs/claude-code_ruby-upgrade-skill.git
cp -r claude-code_ruby-upgrade-skill/ruby-upgrade ~/.claude/skills/
```

### Basic Usage

In Claude Code, open your application's directory and ask in plain language:

```
"Upgrade this app from Ruby 3.1 to 3.2"
"This app is on Ruby 1.9.3, plan the path to 3.3"
"Plan the Ruby upgrade from 2.7 to 3.3"
"Which gems block us from moving to Ruby 3.4?"
```

## Design Decisions & Best Practices

### Sequential Upgrades Only

Each Ruby minor warns about the removals coming in the next one. Skipping a minor means its warnings never ran, so several minors' worth of removals break at once, in the hop least able to tell which change broke what.

### Deprecation-First Approach

Ruby's deprecation warnings are silent by default. The skill turns them on (`RUBYOPT="-W:deprecated"`) and fixes the app-code warnings on the current Ruby, where the old code path still runs and each fix can be verified, before bumping anything.

### Boot Before Trusting the Resolver

A gem's `required_ruby_version` is a claim. `bundle install` succeeding says nothing about whether the gem's code still runs, so every hop boots the app on the target Ruby through its real entrypoint.

## What This Skill Doesn't Do

| Limitation | Explanation |
|------------|-------------|
| **Rails upgrades** | Moving Rails itself is the job of the [rails-upgrade skill](https://github.com/ombulabs/claude-code_rails-upgrade-skill). |
| **Deployment strategies** | Rolling deployments, canary releases and feature flags are out of scope. |
| **Unattended changes** | The skill runs checks and proposes fixes; you review and land each change. |
| **Every gem conflict** | Known blockers are documented, but a tangled dependency graph still needs a human decision (bump, fork, vendor or replace). |

## Contributing

### Adding or Updating Version Guides

1. Fork the repository
2. Create a branch: `git checkout -b add-ruby-X-Y-guide`
3. Add or update files in `ruby-upgrade/version-guides/`, following [CLAUDE.md](CLAUDE.md)
4. Run `bin/lint-skill`
5. Submit a pull request

### Evals

`evals/` holds the test cases used to measure the skill with the [skill-creator](https://github.com/anthropics/skills/tree/main/skills/skill-creator) eval loop. It sits outside `ruby-upgrade/`, so it is not installed with the skill.

- `evals/evals.json`: three prompts, each with the output file it asks for and the assertions that output must meet (plan a 2.7 → 3.3 upgrade, take a 1.9.3 app to 2.3, diagnose a Rails 7.0 app that stopped booting on Ruby 3.4).
- `evals/files/`: small made-up apps and lockfiles the prompts run against, each with known breakages planted in it.
- `evals/grade.rb`: checks every run's output against the assertions and writes the `grading.json` that skill-creator's viewer and benchmark read.

Run the prompts with skill-creator, once with the skill and once without, then grade the iteration:

```bash
ruby evals/grade.rb WORKSPACE/iteration-N
```

The grader expects each output at `WORKSPACE/iteration-N/eval-<name>/<configuration>/run-<n>/outputs/<output_file>`. If your change teaches the skill something new, add an assertion for it, so the next run shows whether the fix reaches the output.

### Guidelines

- Base every claim on primary sources: the Ruby release's `NEWS.md` and release notes, and the gem's own changelog
- Include BEFORE/AFTER code examples
- Keep examples generic: no client, company or application names

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.

## Sponsors

This project is sponsored by:

### [OmbuLabs.ai](https://ombulabs.ai) | Custom AI Solutions

We build custom AI solutions that integrate with your existing workflows. From Claude Code skills to full AI agent systems.

### [FastRuby.io](https://fastruby.io) | Ruby Maintenance, Done Right

The Rails upgrade experts. We've been upgrading Rails applications professionally since 2017, helping companies stay current and secure.

---

**Questions?** Open an issue or reach out to us at [hello@ombulabs.com](mailto:hello@ombulabs.com)
