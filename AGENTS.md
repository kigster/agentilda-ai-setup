# CLAUDE.md

This file guides coding agents (Claude Code, Codex, Pi and others) working in this repository. `CLAUDE.md` is a link to it.

## Skills to Activate Upon Start

- /unslop

## Skills to Activate when Writing Plans, Specs or Coding

- /superpowers:brainstorm
- /writing-plans
- /ruby-conventions, /ruby-rspec-conventions, /ruby-cli-tools

## What this repository is

The `agent-sync` gem. Its one executable, `agent-sync` (also `nsync`), builds a machine's agentic environment from one configuration file: it installs the coding agents and executables the file lists, assembles skills and plugins from the sources it names, copies them and everything under `resources/` into `~/.agents` as real files, then links `~/.agents` into `~/.claude` (and `config/AGENTS.md` to `~/AGENTS.md` and `~/.claude/CLAUDE.md`).

A human runs it; coding agents never do. It never replaces a real file or directory: conflicts are reported and skipped. Links are relative, so the tree survives a different `$HOME`.

The openlanes workflow (`.plans/`, the specialist agents) is a separate gem, [openlanes](https://github.com/kigster/openlanes), and is not developed here.

## Commands

Ruby 4.0 under rbenv: `eval "$(rbenv init -)"` before any Ruby command. Run `direnv allow .` after cloning or after editing `.envrc`, which puts `bin/` and `exe/` on `PATH`.

```bash
bundle install                    # install gems

just test                         # rspec, the whole suite, about 25 seconds
just test spec/agent/sync/paths_spec.rb           # one file
just test spec/agent/sync/paths_spec.rb:12        # one example, by line
just test-coverage                # rspec with SimpleCov; open coverage/index.html
just lint                         # rubocop, reports only
just format                       # rubocop -a, then mdformat on every *.md
just ci                           # lint + test-coverage, what CI runs
just lefthook                     # every pre-commit hook against the whole tree

exe/agent-sync --help             # the CLI from the checkout
just init                         # agent-sync config install, then config edit
just doctor                       # agent-sync install --dry-run
just install                      # agent-sync install
just refresh                      # agent-sync refresh
```

To try the CLI without touching your home directory, point `AGENT_SYNC_ROOT`, `AGENTS_DIR`, `CLAUDE_DIR` and `HOME` at scratch directories.

## Architecture

```mermaid
flowchart LR
  EXE[exe/agent-sync, exe/nsync] --> L[Launcher]
  L --> CLI[CLI registry, dry-cli]
  CLI --> S[Sources: assemble]
  CLI --> C[Copier: copy into ~/.agents]
  CLI --> K[Linker: link into ~/.claude]
  CLI --> CS[ConfigurationSchema]
  P[Paths] --> S & C & K
```

- **`exe/agent-sync`** puts `lib/` on the load path (no Bundler, so a Gemfile in the user's directory cannot change which gems load) and calls `Agent::Sync::Launcher.new(ARGV).execute!`.
- **`Launcher`** runs the dry-cli registry with injected streams, points `$stdin` at its own input for the run, maps `Agent::Sync::Error` subclasses to exit codes, and exits only through `kernel.exit`.
- **`CLI`** (`lib/agent/sync/cli.rb`, commands under `cli/`): `install`, `refresh`, `list`, `agents`, `executables`, `examples`, `config install|edit|validate`, `version`, `completion`. `agents` and `executables` share `CLI::Tools`. A command parses flags and calls library objects; it holds no logic of its own. Every command inherits `CLI::Command`, which adds `-v` and the `paths` and `reporter` helpers.
- **`Sources`** (`sources.rb`, `sources/`): reads and validates the configuration, installs agents and executables, clones or runs each source into `~/.local/share/agent-sync/.sources`, and builds `skills/` and `plugins/` there. The former `install-sources` script.
- **`Copier`** (`copier.rb`, `copier/`): copies `resources/config/AGENTS.md`, `resources/context`, the assembled `skills/` and `plugins/`, and `resources/bin/*` plus `exe/pr-review-labels` into `~/.agents`, resolving every symlink.
- **`Linker`** (`linker.rb`, `linker/`): links `~/.agents` into `~/.claude`, prunes dangling links, and installs the `openlanes` and `agent-lock` gems unless told not to.
- **`Paths`**: every directory, resolved once from `ENV` and `Dir.home`. Nothing else in `lib/` reads `ENV` or `Dir.home`.
- **`Reporter`**: progress lines on STDERR. STDOUT carries only deliverables (`list`, `examples`, `version`, `completion`).
- **Errors**: nothing in `lib/` calls `exit`. Raise an `Agent::Sync::Error` subclass; its `exit_code` is the status (64 usage, 65 `~/.agents` is a symlink, 66 nothing to link, 70 skills not built, 78 configuration, 130 interrupted).

Zeitwerk loads `lib/agent/sync/**`, so a file's path must match its constant, and a file defines one constant. `lib/agent-sync.rb` exists only so `require "agent-sync"` works.

### Repo layout

| Path                                  | What it is                                                                                     |
| :------------------------------------ | :--------------------------------------------------------------------------------------------- |
| `exe/agent-sync`, `exe/nsync`         | The CLI                                                                                        |
| `exe/pr-review-labels`                | Standalone label tool, standard library only, must run on Ruby 2.6; copied to `~/.agents/bin`  |
| `lib/agent/sync/`                     | The library, behind the `Agent::Sync` module in `lib/agent/sync.rb`                             |
| `resources/`                          | Everything that gets installed, shipped inside the gem                                         |
| `resources/config/AGENTS.md`          | The instructions every agent reads; linked to `~/AGENTS.md` and `~/.claude/CLAUDE.md`          |
| `resources/context/`                  | What every agent gets regardless: who Konstantin is, how he works, forbidden identities        |
| `resources/skills/`                   | Skills authored in this repo, folded into the assembled `skills/` by `Sources`                 |
| `resources/bin/`                      | `setup-worktree` and `create-branch-name`, copied to `~/.agents/bin`                           |
| `resources/configuration.example.yml` | The template every configuration starts from; [CONFIGURATION.md](CONFIGURATION.md) documents it |
| `resources/configuration.schema.json` | Its JSON schema                                                                                |
| `spec/`                               | RSpec; `spec/support/aruba.rb` runs the CLI in-process                                         |
| `docs/`                               | Decisions, plans and notes for people                                                          |

## Conventions

- **Every change ends green, and ends in a pull request.** Run `just lint` and `just test` before calling a change done, and fix what they report. Then open a pull request and verify it exists: `gh pr list` printing nothing means the work is not submitted, whatever `git push` said.
- **Specs run the CLI in-process.** Use Aruba with `run_command_and_stop(..., fail_on_error: false)` and `have_exit_status`. Never spawn `exe/agent-sync` from a spec. Build real directories in temp dirs; never mock the filesystem. `spec_helper` loads `rspec-its`; follow `/ruby-rspec-conventions` (`subject` first, `let`, no local or instance variables, one-line `it { is_expected... }`).
- **Coverage floor is 95%**, and `bundle exec yard stats --list-undoc` must stay at 100%: YARD on every class, method and attribute.
- **`Data.define` for value objects**; private `attr_reader`s rather than `@ivar` outside `initialize`. `exe/pr-review-labels` is the exception: Struct, Ruby 2.6.
- **The configuration has two validators that must agree.** `resources/configuration.schema.json` (JSON Schema 2020-12, read by editors and `config validate`) and `Sources` in Ruby (the messages a person reads). `spec/agent/sync/sources/check_spec.rb` feeds the same bad configurations to both. Add a key to one and the spec tells you about the other. The schema uses 2020-12 for `unevaluatedProperties`, the only way to reject a misspelled key while admitting the keys a `oneOf` branch validated.
- **`skills/` and `plugins/` are generated.** Add a source to the configuration and run `agent-sync install`; never install a skill by hand. Anything installed outside that path has no record of where it came from.
- **Concurrency safety.** Several agent sessions may share this checkout. Claim files with `alock acquire <path> "<reason>"` before writing (narrowest scope), release with `alock release-all` at session end. Prefer a worktree for anything longer than a few minutes.
- **Real names and emails** never appear as placeholders in code, docs, specs or fixtures. Use `Alan Turing <alan.turing@manchester.edu>`. `resources/context/forbidden-identities.md` lists the names that must never appear.
- **Commit messages**: imperative mood, subject of 50 characters or fewer, no period; a body only for non-trivial changes, explaining what and why, 30 lines at most; one conceptual change per commit.
- **No co-author trailers**: never add `Co-Authored-By:` or `Claude-Session:` lines to a commit message or a pull request body.
- **Prose** follows `/unslop` as you write: no em dashes, no puffery or hedging, active voice, plain words. Decision documents hold the current decision only; rewrite an entry in place rather than marking it superseded.
- **CLI flags** name their action: `--overwrite`, `--refetch`, never `--force`. A command does its work when run; `-n` / `--dry-run` previews.
