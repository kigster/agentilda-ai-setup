# Plan: agent-sync as a gem

Decisions: [decisions-on-agent-sync-gem.md](../decisions/decisions-on-agent-sync-gem.md).

## PR1: gem skeleton

- [x] `agent-sync.gemspec`, `lib/agent-sync.rb`, `lib/agent/sync.rb` (facade, autoload), `lib/agent/sync/version.rb` (literal); remove `VERSION`
- [x] `scripts/install-sources` → `lib/agent/sync/install_sources.rb`, wrapped in `Agent::Sync::InstallSources`; `exe/install-sources` wrapper
- [x] `bin/config` → `lib/agent/sync/config.rb` as `Agent::Sync::Config`; `exe/agent-sync-config`, `bin/config` symlink
- [x] `scripts/pr-review-labels` → `exe/pr-review-labels`, still one self-contained file (Ruby 2.6, copied to `~/.agents/bin`)
- [x] Gemfile: `gemspec` plus dev/test groups; `standard` out, `rubocop`, `rubocop-rake`, `rubocop-rspec` in
- [x] `.rubocop.yml` from the skill template, autocorrect, `.rubocop_todo.yml` for the rest
- [x] Update specs, `bin/install`, `bin/setup`, `justfile`, `.envrc`, CircleCI, GitHub workflows, docs that name `scripts/`
- [x] `bundle exec rspec` and `bundle exec rubocop` green; open PR

## PR2: the CLI

- [x] dry-cli registry, Launcher, Zeitwerk, `exe/agent-sync`, `exe/nsync`
- [x] `install`, `refresh`, `examples`, `config install|edit|validate` (JSON schema); Ruby port of `bin/install` and `bin/setup`
- [x] Move everything installed (skills, plugins, commands, agents, context, config) into `resources/`, shipped in the gem; working tree under `~/.local/share/agent-sync`; `$AGENT_SYNC_ROOT` (plus `AGENTS_DIR`, `CLAUDE_DIR`, `AGENT_SYNC_RESOURCES`)
- [x] In-process Aruba through the Launcher (injected streams, `kernel.exit`), and the existing process-spawning specs moved onto it so the suite runs fast; remove `exe/install-sources`, `exe/agent-sync-config`

- [x] Apply the code conventions in the decisions doc: `Data.define` for `Source`/`Tool`, YARD, rspec-its specs, SimpleCov floor of 95%

## PR3: vendoring

- [ ] `rake vendor:archive` → `vendor/deps.zstd` (git-ignored), `rake build` depends on it
- [ ] Unpack-on-run timestamp check into `~/.local/share/agent-sync/vendor/bundle`; Bundler load
- [ ] Afterwards: formula in kigster/homebrew-tap
