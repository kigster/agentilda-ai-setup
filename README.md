# agent-sync (v3.0.0)

[![CircleCI](https://dl.circleci.com/status-badge/img/gh/kigster/openlanes/tree/main.svg?style=svg&circle-token=CCIPRJ_DrNBun6pLLc988EVbduHJm_9ec6ada64b6bd9406d19ca4e1aa56a249c20087d)](https://dl.circleci.com/status-badge/redirect/gh/kigster/openlanes/tree/main)

#### What is this?

This repo is the `agent-sync` gem, which ensures a consistent vendor-neutral agentic setup on your computer, coupled with an agentic software team that diligently creates your feature specs in collaboration with you, and then works on them until they become reviewed, CI-passing PRs that you get to merge.

Here is a screenshot of agents working on two plans at the same time, but on two different phases of the process:

> [!NOTE]
> 1. **[`openlanes`](https://github.com/kigster/openlanes)** is the Ruby Gem, which is a CLI tool that creates and manages the `.plans` folder, and comes with eight or so specialized agents that take a spec.md file and work through it until it's a set of PRs open, reviewed, and passing on your CI. It does not automatically merge anything.
> 1. **[`agent-sync`](https://github.com/kigster/agent-sync)** is a Ruby gem with one executable, `agent-sync` (also `nsync`). It comes with the **[`configuration.yml`](https://github.com/kigster/agent-sync/blob/main/resources/configuration.example.yml)** file, which lists the installation commands for the coding agents you'd like to install locally, any other executables you might want (for instance, it installs `bt` — braintrust's CLI utility), and then you can list any number of Github Repos and use them to install skills, plugins, commands from them, specifying exactly which you want to install and which you want to exclude. Moreover you can specify a sub-directory of a github repo to install from.
> 1. The final piece of the puzzle is the locking gem **[`agent-lock`](https://github.com/kigster/agent-lock)**. This flexible gem comes with the executable `alock` and a skill teaching agents how to use it. Using `alock` agents can work in parallel in the same worktree but on different files, sub-folders, and so on. The gem uses locally running Redis as the default backend, and if that's not available, it uses the file system. The choice of the backend happens once and is saved in the git-ignored file in your local working repo.
>
> Together, the three repos, after installation provide you with the consistent way to replicate your `~/.agents` and `~/.claude` folders on multiple computers, and to enable a consistent agentic software team workflow across any number of many projects.

______________________________________________________________________

#### Quick Install

```bash
gem install agent-sync openlanes agent-lock

agent-sync config install   # copy the example to ~/.local/config/openlanes-configuration.yml
agent-sync config edit      # edit it in $EDITOR; it is validated when you save
agent-sync install          # assemble, copy into ~/.agents, link into ~/.claude
```

`nsync` is the same executable as `agent-sync`. A human runs it to build and maintain the machine's agentic environment; coding agents never run it.

```
COMMANDS
  install        Install everything the configuration lists into ~/.agents, then link it into ~/.claude
  refresh        Pull every source, update skills and plugins in ~/.agents, and relink; runs no installers
  examples       Print the example configuration (configuration.example.yml)
  config         Subcommands: install, edit, validate
  version        Print the version
  completion     Print a shell completion script
```

Every command that writes takes `-n` / `--dry-run`. `agent-sync COMMAND --help` lists the rest.

## Configuration

The configuration is per machine, because which skills and which coding agents a machine should have is a property of that machine. `agent-sync` reads the first of these that exists:

1. `~/.local/config/openlanes-configuration.yml`, which `agent-sync config install` creates
1. `~/.openlanes-configuration.yml`
1. `~/.local/share/agent-sync/configuration.yml`, which a first `install` seeds from the example when neither home file exists, and then stops so you can read it before anything is installed

```bash
agent-sync config install --overwrite     # start over; the old file is backed up to a temp directory first
agent-sync config validate                # check the file in use against configuration.schema.json
agent-sync config validate other.yml      # or any other file
agent-sync examples > my.yml              # the template, on STDOUT
```

It has three top-level keys. `agents:` names the coding agents and the vendor's own install line for each. `executables:` is the same block for everything else that should be on PATH. `sources:` names where skills and plugins come from: a repository (`type: skills`, `type: plugin` for one bundle, `type: plugins` for a directory of them) or a command (`type: command`, for something like Braintrust's `bt`, which ships its skill through its own CLI). Any source can narrow itself:

```yaml
- name: ruby-marketplace
  type: skills
  repo: https://github.com/hoblin/claude-ruby-marketplace
  path: plugins
  include_skills: /\A(rspec|activerecord)\z/   # exclude_skills too, if you want both
  agents: [claude]                             # or exclude_agents, never both
```

Filters match the name a thing installs as, not its path inside the source. Set both keys of a pair and they apply in the order the file writes them, last match winning, so `include_plugins: /.*/` followed by `exclude_plugins: /\Aruby-lsp\z/` takes every bundle but that one. A source no configured agent would read is skipped and reported.

**Tightening a filter takes skills back as well as adding them.** The next run unlinks whatever it installed last time and no longer installs, and the link step sweeps the dangling links out of `~/.claude/skills`.

## What install does

Three steps:

1. **Assemble.** Clone or update every source into `~/.local/share/agent-sync/.sources`, and build `skills/` and `plugins/` beside it, together with the skills the gem ships in `resources/skills`.
1. **Copy** that, plus `resources/config/AGENTS.md`, `resources/commands`, `resources/context` and the helper scripts (`pr-review-labels`, `setup-worktree`, `create-branch-name`), into `~/.agents`, with every symlink resolved. `~/.agents` holds real files and depends on nothing else afterwards.
1. **Link** `~/.agents` into `~/.claude`: `~/AGENTS.md` and `~/.claude/CLAUDE.md` point at `config/AGENTS.md`, and every other folder is linked whole, or item by item when `~/.claude` already has a real folder of that name (`skills`, `commands`, `agents`, `plugins`). A real file or directory is never replaced: it is reported as a conflict and skipped.

```bash
agent-sync install                  # copy what is missing, never overwrite
agent-sync install --overwrite      # replace what is in ~/.agents, repoint links aimed elsewhere
agent-sync install --refetch        # wipe the cloned sources and clone every one again
agent-sync install --no-sources     # skip step 1; copy what is already assembled
agent-sync install --no-setup       # skip step 3
agent-sync install --no-executables # run no agent or executable installer (claude, npx, curl)
agent-sync install --no-gems        # skip gem install openlanes agent-lock
agent-sync install --skills --plugins --commands   # copy only these; the flags combine
agent-sync refresh                  # pull every source, update ~/.agents, relink
```

A folder already in `~/.agents` is compared item by item: what is missing is copied, what is there is left alone unless you pass `--overwrite`. If `skills/` is missing after step 1, `install` stops rather than installing a tree with no skills and reporting success.

## What is in here

| Path                                  | What it is                                                                                     |
| :------------------------------------ | :--------------------------------------------------------------------------------------------- |
| `exe/agent-sync`, `exe/nsync`         | The command line                                                                               |
| `exe/pr-review-labels`                | Applies the emoji-review verdict labels to a pull request. Standalone, standard library only   |
| `lib/agent/sync/`                     | The gem: `Sources` (assemble), `Copier` (copy), `Linker` (link), and the `CLI` commands         |
| `resources/`                          | Everything that gets installed, shipped inside the gem                                         |
| `resources/config/AGENTS.md`          | The instructions every agent reads, linked to `~/AGENTS.md` and `~/.claude/CLAUDE.md`          |
| `resources/context/`                  | What every agent gets regardless, including `about-me.md`, which you should make about you     |
| `resources/skills/`                   | Skills authored in this repo                                                                   |
| `resources/commands/`                 | Slash commands that wrap `openlanes` with the right guardrails                                 |
| `resources/bin/`                      | `setup-worktree` and `create-branch-name`, copied to `~/.agents/bin`                           |
| `resources/configuration.example.yml` | The template every configuration starts from; `configuration.schema.json` is its schema        |
| `docs/`                               | Documentation for people rather than context for agents                                        |

To work on the gem from a checkout, `bundle install`, then `exe/agent-sync` runs from `lib/`. Point `AGENT_SYNC_ROOT`, `AGENTS_DIR` and `CLAUDE_DIR` at scratch directories to try it without touching your home directory.

### Vendor neutrality

`config/AGENTS.md`, `context/` and the scripts in `~/.agents/bin` are portable: any agent that can read a file and run a command uses them. `skills/` is Anthropic's format and is installed only for Claude.

______________________________________________________________________

 Agentic Workflow

> [!NOTE]
> For full information on the workflow states and transitions, please run `tilda docs` and read the file it generates, and prints the path to it on your screen.

This repository originallhy contained a ruby gem that was the orchestrator of the Agentic Team Workflow. This gem has since been moved out of this repository into it's own, and (hopefully) by the time you read this, it will also be on RubyGems, so you can install it with `gem install openlanes`.

The gem is a Ruby CLI command `tilda` that keeps a project's specifications, plans and pull requests documents in the `.plans`, and drives a team of specialist agents over them. The agents implement the following workflow:

```
# Hppy path
⚪️ New ──▶ 
    🔎 Researched ──▶ 
        ⭐️ Planned ──▶ o
            🟡 Building ──▶ 
                🎨 Building UI ──▶ 
                    🟢 Ready for Review ──▶ 
                    👀 In Review ──▶ 
                        ✅ Approved
```

There are five agents, each tuned for a specific task.

- research,
- then a written specification,
- then a plan,
- then a frontend end, backend,
- submit PR,
- and perform an adversarial review.

Install the gem with `gem install openlanes` and then run `tilda -h` for more options. It's also recommended to add command completion to your shell. Eg, for zsh:

```bash
# ~/.zshrc
grep -q openlanes "${HOME}"/.zshrc || echo 'eval "$(openlanes completion zsh)"' >> "${HOME}/.zshrc"
```

______________________________________________________________________

© 2026 Konstantin Gredeskoul, MIT License
