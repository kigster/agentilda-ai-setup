# Decisions on the agent-sync gem

## Packaging

- The repo becomes the Ruby gem `agent-sync`, module `Agent::Sync`, files under `lib/agent/sync/` (same convention as `agent-lock`).
- `gem install agent-sync` must need no other gem. The gem ships a zstd-compressed archive of its runtime dependencies (dry-cli and its extensions, Zeitwerk, and what they pull in). Every run loads them through Bundler from `~/.local/share/agent-sync/vendor/bundle`.
- `rake vendor:archive` builds the archive with `bundle install` (runtime group only) into a temp directory, then `tar --zstd`. It writes `vendor/deps.zstd`, which is git-ignored and built before every publish to rubygems; `rake build` depends on it.
- On each run, `nsync` compares `vendor/deps.zstd` in the gem with `~/.local/share/agent-sync/vendor/bundle`. A missing folder, or an archive newer than the folder, means unpack first; a newer folder is used as it is.
- The gem's floor is Ruby 4.0, which dry-cli-help and dry-cli-ui need.
- Everything the gem installs lives under `resources/` and ships inside the gem: skills, plugins, commands, agents, `context/`, `config/AGENTS.md` and the configuration template.
- The working tree (`.sources/`, `skills/`, `plugins/`) is built under `~/.local/share/agent-sync`, then copied into `~/.agents`. `--root DIR` or `$AGENT_SYNC_ROOT` points it at a checkout for development.
- A Homebrew formula in <https://github.com/kigster/homebrew-tap> installs the same thing. It is added after the first rubygems release, because it needs a published sha256.
- The version is a literal in `lib/agent/sync/version.rb`. The `VERSION` file goes away; `just version` reads the constant.

## Command line

- Built per the `ruby-cli-tools` skill: dry-cli, dry-cli-help, dry-cli-autocomplete, dry-cli-ui, Zeitwerk, a `Launcher`, and an in-process Aruba suite. Specs run commands in-process through the Launcher rather than spawning processes, so the suite stays fast.
- One executable, `exe/agent-sync`, plus `exe/nsync` as its full alias.
- A human runs these commands to create and manage the local agentic environment. Coding agents never run the gem afterwards.
- Every command that sets up the agentic environment becomes a subcommand of it:
  - `install`: install-sources, then copy into `~/.agents`, then link `~/.agents` into `~/.claude` (today: `bin/install` followed by `bin/setup`).
  - `refresh`: `git pull` every source and relink. Runs no agent, executable or command installers.
  - `examples`: print `configuration.example.yml`.
  - `config install`: copy `configuration.example.yml` to `~/.local/config/openlanes-configuration.yml` (today: `bin/config`).
  - `config edit`: open that file in `$EDITOR`.
  - `config validate`: check that file against `configuration.schema.json`.
- `bin/install` and `bin/setup` are ported to Ruby inside the gem.
- `pr-review-labels`, `setup-worktree` and `create-branch-name` stay standalone, ship in the gem, and `install` copies them to `~/.agents/bin`. `pr-review-labels` stays stdlib-only and runs on Ruby 2.6.

## Code conventions (`ruby-conventions` skill)

- Value objects are `Data.define`; `Struct` only in `exe/pr-review-labels`, which must run on Ruby 2.6.
- State through accessors (private when internal); `@ivar` assigned only in `initialize`.
- YARD on every new module, class, method and attribute; `bundle exec yard stats --list-undoc` must not drop.
- dry-rb first: dry-monads for results, dry-types/dry-schema for the configuration, dry-cli with one abstract base command holding the shared I/O helpers (results to STDOUT; `info` boxes, `warn`, `error` to STDERR).
- Concurrency through concurrent-ruby; concurrent work displayed with spinners (`ui.multi_spinner`).
- Specs (`ruby-rspec-conventions` skill): `subject` first, then `let`/`let!`; no local or instance variables; nested `describe 'when ...'` blocks that override one `let` each; one-line `it { is_expected.to ... }` and `its(:attr)` from rspec-its, at most one dot; `described_class`, never the constant; `instance_double` over `double`; `expect { }` only for raises and changes.
- SimpleCov with `minimum_coverage 95`, enforced once specs run in-process (PR2).
- `CHANGELOG.md` is generated with github_changelog_generator.

## Tooling

- `bundle exec rspec` and `bundle exec rubocop` both run from the root. The Rakefile is the `ruby-conventions` default plus `desc` lines that rubocop-rake requires.
- RuboCop uses the skill template: relaxed.ruby.style, `rubocop-rake`, `rubocop-rspec`, new cops on, and a generated `.rubocop_todo.yml` for what autocorrect cannot fix. `standard` is removed.

## Delivery

Three stacked pull requests:

1. Gem skeleton: gemspec, `Agent::Sync` namespace, RuboCop on the skill template, specs green.
1. The `agent-sync` / `nsync` CLI: `install`, `refresh`, `examples`, `config install|edit|validate`, Launcher, Aruba, the move of installable content into `resources/`, and the Ruby port of `bin/install` and `bin/setup`.
1. Vendoring: `rake vendor:archive`, `vendor/deps.zstd`, the unpack-on-run check and the Bundler load.
