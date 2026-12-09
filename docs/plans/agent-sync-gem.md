# Plan: agent-sync as a gem

Decisions: [decisions-on-agent-sync-gem.md](../decisions/decisions-on-agent-sync-gem.md).

## PR1: gem skeleton (#36)

- [x] `agent-sync.gemspec`, `Agent::Sync` namespace, version literal in `lib/agent/sync/version.rb`
- [x] Ruby scripts moved into the gem; `exe/pr-review-labels` stays one self-contained file (Ruby 2.6)
- [x] RuboCop on the skill template; `bundle exec rspec` and `bundle exec rubocop` green

## PR2: the CLI (#37)

- [x] dry-cli registry, Launcher, Zeitwerk, `exe/agent-sync`, `exe/nsync`
- [x] `install`, `refresh`, `examples`, `config install|edit|validate`, `version`, `completion`
- [x] `Sources`, `Copier` and `Linker` replace `install-sources`, `bin/install` and `bin/setup`
- [x] Installed content under `resources/`; working tree under `~/.local/share/agent-sync`
- [x] In-process Aruba specs; coverage floor 95%; YARD at 100%
- [x] `type: framework` sources
- [x] Docs rewritten for the gem; old slash commands removed

## PR3: vendoring

- [ ] `rake vendor:archive` → `vendor/deps.zstd` (git-ignored), `rake build` depends on it
- [ ] Unpack-on-run timestamp check into `~/.local/share/agent-sync/vendor/bundle`; Bundler load
- [ ] Afterwards: formula in kigster/homebrew-tap
