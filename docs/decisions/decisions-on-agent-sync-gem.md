# Decisions on the agent-sync gem

## Packaging

- The repo becomes the Ruby gem `agent-sync`, module `Agent::Sync`, files under `lib/agent/sync/` (same convention as `agent-lock`).
- `gem install agent-sync` must need no other gem. The gem ships a zstd-compressed archive of its runtime dependencies (dry-cli and its extensions, Zeitwerk, and what they pull in). Every run loads them through Bundler from `~/.local/share/agent-sync/vendor/bundle`.
- `rake vendor:archive` builds the archive with `bundle install` (runtime group only) into a temp directory, then `tar --zstd`. It writes `vendor/deps.zstd`, which is git-ignored and built before every publish to rubygems; `rake build` depends on it.
- On each run, `nsync` compares `vendor/deps.zstd` in the gem with `~/.local/share/agent-sync/vendor/bundle`. A missing folder, or an archive newer than the folder, means unpack first; a newer folder is used as it is.
- The gem's floor is Ruby 4.0, which dry-cli-help and dry-cli-ui need.
- Everything the gem installs lives under `resources/` and ships inside the gem: `skills/`, `context/`, `config/AGENTS.md`, `bin/` (`setup-worktree`, `create-branch-name`) and the configuration template and schema. The old `/plan-*` and `/create-pr*` slash commands are gone: openlanes ships its own skills.
- The working tree (`.sources/`, `skills/`, `plugins/`) is built under `~/.local/share/agent-sync`, then copied into `~/.agents`. `AGENT_SYNC_ROOT`, `AGENTS_DIR`, `CLAUDE_DIR` and `AGENT_SYNC_RESOURCES` move each directory, for development and for specs.
- A Homebrew formula in <https://github.com/kigster/homebrew-tap> installs the same thing. It is added after the first rubygems release, because it needs a published sha256.
- The version is a literal in `lib/agent/sync/version.rb`. The `VERSION` file goes away; `just version` reads the constant.

## Command line

- Built per the `ruby-cli-tools` skill: dry-cli, dry-cli-help, dry-cli-autocomplete, dry-cli-ui, Zeitwerk, a `Launcher`, and an in-process Aruba suite. Specs run commands in-process through the Launcher rather than spawning processes, so the suite stays fast.
- One executable, `exe/agent-sync`, plus `exe/nsync` as its full alias.
- A human runs these commands to create and manage the local agentic environment. Coding agents never run the gem afterwards.
- Every command that sets up the agentic environment is a subcommand of it:
  - `install`: assemble skills and plugins from the configuration (`Sources`), copy them into `~/.agents` with every link resolved (`Copier`), then link `~/.agents` into `~/.claude` (`Linker`).
  - `refresh`: `git pull` every source, copy the changed skills and plugins over the ones in `~/.agents`, and relink. Runs no agent, executable, command or gem installers.
  - `list`: every configured source, how it is narrowed, and what it installed. Reads only.
  - `agents [list|install|update] [NAME...]` and `executables …`: report the entries of that block (the default), install what is missing (`--reinstall` reruns an installer for one already here), or run each `update:` line.
  - `examples`: print `configuration.example.yml`.
  - `config install`: copy `configuration.example.yml` to `~/.local/config/openlanes-configuration.yml`, and `configuration.schema.json` beside it on every run, so the file's `$schema=./configuration.schema.json` line resolves. `--overwrite` backs the old configuration up to a temp directory first.
  - `config edit`: open that file in `$EDITOR`, then validate it.
  - `config validate [FILE]`: check that file against `configuration.schema.json`.
- Flags name their action: `--overwrite` (replace what is in `~/.agents`, repoint links aimed elsewhere) and `--refetch` (re-clone every source) replace the old `--force`. `-n` / `--dry-run` everywhere that writes.
- `install --no-gems` skips `gem install openlanes agent-lock`, which the link step otherwise runs.
- Nothing in `lib/` calls `exit`. Errors carry their exit code and the Launcher maps them: 64 usage, 65 `~/.agents` is a symlink, 66 nothing to link, 70 skills not built, 78 configuration, 130 interrupted.
- The link step skips only `config/` in `~/.agents`: `AGENTS.md` is linked by name, so linking the folder would show it to Claude twice.
- Every path comes from one `Paths` value built from the environment (`AGENT_SYNC_ROOT`, `AGENTS_DIR`, `CLAUDE_DIR`, `AGENT_SYNC_RESOURCES`), so nothing below the CLI reads `ENV` or `Dir.home`.
- `pr-review-labels`, `setup-worktree` and `create-branch-name` stay standalone, ship in the gem, and `install` copies them to `~/.agents/bin`. `pr-review-labels` stays stdlib-only and runs on Ruby 2.6.

## Configuration

- Source types: `skills`, `plugin`, `plugins` clone a repository; `command` runs `install:` and adopts the skills and bundles it wrote; `framework` runs `install:` the same way and adopts nothing, because a framework installs more than skills or plugins, wherever it likes. Filters, `path` and `adopt` are refused on a framework.
- `agents:` and `executables:` entries carry an `update:` line. Only `agent-sync agents update` and `agent-sync executables update` run it; `install` and `refresh` never do.

## Code conventions (`ruby-conventions` skill)

- Value objects are `Data.define`; `Struct` only in `exe/pr-review-labels`, which must run on Ruby 2.6.
- State through accessors (private when internal); `@ivar` assigned only in `initialize`.
- YARD on every new module, class, method and attribute; `bundle exec yard stats --list-undoc` must not drop.
- dry-cli with one abstract base command, `CLI::Command`, holding the shared flags and helpers. Deliverables go to STDOUT; progress goes to STDERR through `Reporter`, one glyph line per step (✓ · ! ✗).
- Failures are exceptions: `Agent::Sync::Error` subclasses, each carrying its exit code. No result monads.
- The configuration is checked twice, by `configuration.schema.json` through json_schemer (editors and `config validate`) and by the Ruby parser in `Sources` (the messages `install` prints). `check_spec.rb` holds them to the same answers.
- Work runs in sequence. Cloning sources in parallel, shown with `ui.multi_progress`, is planned (see the plan).
- Specs (`ruby-rspec-conventions` skill): `subject` first, then `let`/`let!`; no local or instance variables; nested `describe 'when ...'` blocks that override one `let` each; one-line `it { is_expected.to ... }` and `its(:attr)` from rspec-its, at most one dot; `described_class`, never the constant; `instance_double` over `double`; `expect { }` only for raises and changes.
- SimpleCov with `minimum_coverage 95`, enforced once specs run in-process (PR2).
- `CHANGELOG.md` is generated with github_changelog_generator.

## Tooling

- `bundle exec rspec` and `bundle exec rubocop` both run from the root. The Rakefile is the `ruby-conventions` default plus `desc` lines that rubocop-rake requires.
- RuboCop uses the skill template: relaxed.ruby.style, `rubocop-rake`, `rubocop-rspec`, new cops on, and a generated `.rubocop_todo.yml` for what autocorrect cannot fix. `standard` is removed.

## Delivery

Three stacked pull requests:

1. Gem skeleton: gemspec, `Agent::Sync` namespace, RuboCop on the skill template, specs green.
1. The `agent-sync` / `nsync` CLI: `install`, `refresh`, `list`, `agents`, `executables`, `examples`, `config install|edit|validate`, Launcher, Aruba, the move of installable content into `resources/`, and the Ruby port of `bin/install` and `bin/setup`.
1. Vendoring: `rake vendor:archive`, `vendor/deps.zstd`, the unpack-on-run check and the Bundler load.
