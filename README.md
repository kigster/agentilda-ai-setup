# agent-sync

[![Ruby](https://github.com/kigster/agent-sync/actions/workflows/main.yml/badge.svg)](https://github.com/kigster/agent-sync/actions/workflows/main.yml) ![Coverage](docs/badges/coverage_badge.svg)

`agent-sync` builds and maintains the agentic environment on a development machine from one configuration file: the coding agents (Claude, Codex, Pi, Grok, Cursor and others), the executables they rely on, and the skills and plugins they load, from any number of git repositories. Run it on every machine you work on and they all end up with the same `~/.agents` and `~/.claude`.

It is for the person who sets up the machine. Coding agents never run it; they read what it installed.

It belongs to a set of three gems:

- **agent-sync** (this one) installs and syncs the agents, skills and plugins.
- **[openlanes](https://github.com/kigster/openlanes)** drives a team of specialist agents over a project's `.plans/` folder, from spec to reviewed pull request. It never merges.
- **[agent-lock](https://github.com/kigster/agent-lock)** gives agents advisory file locks (`alock`), so several can work in one checkout without overwriting each other.

## Install

```bash
gem install agent-sync          # Ruby 4.0 or newer

agent-sync config install       # copy the example to ~/.local/config/openlanes-configuration.yml
agent-sync config edit          # edit it in $EDITOR; it is validated when you save
agent-sync install --dry-run    # see what it would do
agent-sync install              # do it
```

`nsync` is the same executable as `agent-sync`.

> [!WARNING]
> `install` runs the installers your configuration lists, often `curl … | sh`. Read the file before you run it. agent-sync never replaces a real file or directory, but the installers may.

## Commands

| Command                             | What it does                                                                                                 |
| :---------------------------------- | :----------------------------------------------------------------------------------------------------------- |
| `agent-sync install`                | Install the agents and executables, assemble skills and plugins, copy into `~/.agents`, link into `~/.claude` |
| `agent-sync refresh`                | Pull every source, update the skills and plugins in `~/.agents`, relink. Runs no installers                  |
| `agent-sync list`                   | Show every source, how it is narrowed, and what it installed                                                 |
| `agent-sync agents [VERB] [NAME…]`  | `list` (default) what is here, `install` what is missing, or `update` with each entry's `update:` line       |
| `agent-sync executables [VERB] […]` | The same, for the `executables:` block                                                                       |
| `agent-sync config install`         | Copy the example configuration to `~/.local/config/openlanes-configuration.yml`, with its JSON schema        |
| `agent-sync config edit`            | Open the configuration in `$EDITOR`, then validate it                                                        |
| `agent-sync config validate [FILE]` | Check the configuration (or FILE) against the JSON schema                                                    |
| `agent-sync examples`               | Print the example configuration                                                                              |
| `agent-sync version`                | Print the version                                                                                            |
| `agent-sync completion bash\|zsh`   | Print a shell completion script                                                                              |

Every command that writes takes `-n` / `--dry-run`, and every command takes `-v` (full backtrace on failure) and `--help`.

For shell completion, add one line to your shell's startup file:

```bash
eval "$(agent-sync completion zsh)"    # ~/.zshrc, after compinit
eval "$(agent-sync completion bash)"   # ~/.bashrc
```

### Agents and executables

```bash
agent-sync agents                     # which agents are here, and how to install the rest
agent-sync agents install claude      # install one that is missing
agent-sync agents install --reinstall # run the installers even for agents already here
agent-sync agents update              # run every agent's update: line
agent-sync executables update bt -n   # what bt's update: line would run
```

### `install` flags

```bash
agent-sync install                  # copy what is missing, never overwrite
agent-sync install --overwrite      # replace what is in ~/.agents, repoint links that aim elsewhere
agent-sync install --refetch        # wipe the cloned sources and clone every one again
agent-sync install --no-sources     # skip assembling; copy what is already assembled
agent-sync install --no-setup       # copy into ~/.agents, but do not link into ~/.claude
agent-sync install --no-executables # run no agent, executable or source installer
agent-sync install --no-gems        # skip gem install openlanes agent-lock
agent-sync install --skills         # copy only skills; --plugins likewise; the two combine
```

## Configuration

The configuration is per machine. agent-sync reads the first of these that exists:

1. `~/.local/config/openlanes-configuration.yml`, which `agent-sync config install` creates
1. `~/.openlanes-configuration.yml`
1. `~/.local/share/agent-sync/configuration.yml`, which a first `install` seeds from the example when neither exists, then stops so you can read it

It has three lists: `agents:` (the coding agents and their install lines), `executables:` (everything else that should be on `PATH`) and `sources:` (where skills and plugins come from: a repository, a command, or a framework). Sources can be narrowed with regular expressions and limited to particular agents.

```yaml
sources:
  - name: ruby-marketplace
    type: skills
    repo: https://github.com/hoblin/claude-ruby-marketplace
    path: plugins
    include_skills: /\A(rspec|activerecord)\z/
    agents: [claude]
```

[CONFIGURATION.md](CONFIGURATION.md) documents every key. [`resources/configuration.example.yml`](resources/configuration.example.yml) is the author's own configuration and a working example of each.

## What install does

1. **Installs** every missing entry under `agents:` and `executables:`.
1. **Assembles** every source into `~/.local/share/agent-sync`: clones or pulls it into `.sources/<name>` (or runs its command there), then builds `skills/` and `plugins/`, together with the skills this gem ships.
1. **Copies** that into `~/.agents`, with the gem's `AGENTS.md`, context files and helper scripts (`pr-review-labels`, `setup-worktree`, `create-branch-name` into `~/.agents/bin`). Every symlink is resolved, so `~/.agents` holds real files and depends on nothing else. What is already there is left alone unless you pass `--overwrite`.
1. **Links** `~/.agents` into `~/.claude`: `~/AGENTS.md` and `~/.claude/CLAUDE.md` point at `~/.agents/config/AGENTS.md`, and every other folder is linked whole, or item by item when `~/.claude` already has a real folder of that name. A real file or directory is never replaced; it is reported as a conflict and skipped.

Tightening a filter takes skills back as well as adding them: the next run removes what it installed before and no longer installs, and the link step sweeps the dangling links out of `~/.claude/skills`.

Add `~/.agents/bin` to your `PATH`; `install` reminds you when it is missing.

## What the gem ships

| Path                                  | What it is                                                                            |
| :------------------------------------ | :------------------------------------------------------------------------------------ |
| `resources/config/AGENTS.md`          | The instructions every agent reads, linked to `~/AGENTS.md` and `~/.claude/CLAUDE.md` |
| `resources/context/`                  | What every agent gets regardless, including `about-me.md`. Make it about you          |
| `resources/skills/`                   | Skills written for this setup                                                         |
| `resources/bin/`                      | `setup-worktree` and `create-branch-name`                                             |
| `exe/pr-review-labels`                | Applies emoji-review verdict labels to a GitHub pull request; standard library only   |
| `resources/configuration.example.yml` | The example configuration, with its schema beside it                                  |

`config/AGENTS.md`, `context/` and `~/.agents/bin` are portable: any agent that reads a file and runs a command can use them. Skills are Anthropic's format and are installed for Claude.

## Developing

```bash
git clone https://github.com/kigster/agent-sync && cd agent-sync
bundle install
just test           # the suite, in-process, about 25 seconds
just lint           # rubocop
exe/agent-sync -h   # the CLI from the checkout
```

Point `HOME`, `AGENT_SYNC_ROOT`, `AGENTS_DIR` and `CLAUDE_DIR` at scratch directories to try it without touching your own. [AGENTS.md](AGENTS.md) describes the architecture and conventions.

______________________________________________________________________

© 2026 Konstantin Gredeskoul, MIT License
