# Configuring agent-sync

One YAML file decides what `agent-sync install` puts on this machine: which coding agents, which other executables, and which skills and plugins, from where. This document covers every key.

> [!WARNING]
> `install` runs the commands this file names: vendor installers (often `curl … | sh`), `npx`, `git clone`. Read every line before you run it, and back up `~/.claude` and `~/.agents` if you are unsure. agent-sync never replaces a real file or directory, but the installers you list may.

## Where the file lives

The first of these that exists is the configuration:

1. `~/.local/config/openlanes-configuration.yml`, which `agent-sync config install` creates
1. `~/.openlanes-configuration.yml`
1. `~/.local/share/agent-sync/configuration.yml`, which a first `install` seeds from the example when neither home file exists. It then stops, so you can read the file before anything is installed.

```bash
agent-sync config install              # copy the example, and its JSON schema, to ~/.local/config/
agent-sync config install --overwrite  # start over; the old file is backed up to a temp directory first
agent-sync config edit                 # open it in $EDITOR, then validate what you saved
agent-sync config validate             # check the file in use against configuration.schema.json
agent-sync config validate other.yml   # check any other file
agent-sync examples                    # print the example, which is the configuration the author uses
```

The example is [`resources/configuration.example.yml`](resources/configuration.example.yml) and the schema is [`resources/configuration.schema.json`](resources/configuration.schema.json) (JSON Schema 2020-12). Editors with the YAML language server read the schema and complete keys as you type.

Validation happens twice, and the two agree: `config validate` checks the schema, and `install` checks the same rules in Ruby, with messages that name the key and suggest the one you probably meant.

## What install does with it

```mermaid
flowchart LR
  C[configuration] --> A[agents: installers]
  A --> E[executables: installers]
  E --> S[sources]
  S --> SRC["~/.local/share/agent-sync/.sources/&lt;name&gt;"]
  SRC --> SK[skills/]
  SRC --> PL[plugins/]
  SK --> AG["~/.agents"]
  PL --> AG
  AG --> CL["~/.claude (links)"]
```

1. Installs every missing entry under `agents:`, then under `executables:`. Binaries come first because a source may need one: `bt setup skills` cannot run without `bt`.
1. Clones or updates every source into `~/.local/share/agent-sync/.sources/<name>`, or runs its command there, and builds `skills/` and `plugins/` beside it, together with the skills the gem ships.
1. Copies the result into `~/.agents` as real files, then links `~/.agents` into `~/.claude`.

`agent-sync install --no-executables` skips step 1 and every source command. `agent-sync refresh` pulls every source and relinks without running any installer. `agent-sync install --refetch` wipes `.sources` and clones everything again, which is the answer to "these skills went stale and I cannot tell where they came from."

## Top-level keys

```yaml
agents: [...]       # the coding agents
executables: [...]  # everything else that should be on PATH
sources: [...]      # where skills and plugins come from
```

Any other key is an error.

## `agents:` and `executables:`

Both blocks take the same entries:

```yaml
agents:
  - name: claude
    installer: curl -fsSL https://claude.ai/install.sh | bash
    exists: command -V claude >/dev/null
    update: claude update

executables:
  - name: no-mistakes
    installer: curl -fsSL https://raw.githubusercontent.com/kunchenguid/no-mistakes/main/docs/install.sh | sh
    exists: command -V no-mistakes >/dev/null
```

| Key         | Required | Meaning                                                                                                                                   |
| :---------- | :------- | :---------------------------------------------------------------------------------------------------------------------------------------- |
| `name`      | yes      | What it is called. Sources name agents in `agents:` / `exclude_agents:` by this.                                                          |
| `installer` | yes      | The vendor's own install line, copied from their install page. It runs through a shell, because a `curl … \| sh` needs one.               |
| `exists`    | no       | How to tell it is already installed. Any command line, through a shell; exit 0 means installed and the installer is skipped. Without it, the check is whether something named `name` is on `PATH`. |
| `update`    | no       | How to bring it up to date. Only `agent-sync agents update` (or `executables update`) runs it.                                                                         |

Write `exists:` for a binary named differently from its entry, one that lives outside `PATH`, or one where being on `PATH` is not the same as being set up.

The `agents:` list is also what a source's `agents:` and `exclude_agents:` are matched against.

## `sources:`

Every source has a `name` and a `type`:

| Type        | What it installs                                                                                                                         |
| :---------- | :--------------------------------------------------------------------------------------------------------------------------------------- |
| `skills`    | Clones `repo`. Every `SKILL.md`-rooted directory under `path` (the repository root by default), at any depth, becomes `skills/<dir-name>`. |
| `plugin`    | Clones `repo`. The directory at `path` becomes one bundle, `plugins/<name>`. Its own `skills/` children are also installed as skills.     |
| `plugins`   | Clones `repo`. Every directory under `path` becomes its own bundle, which is the shape of a marketplace repository.                       |
| `command`   | No repository. Runs `install:`, then installs the skills and bundles it wrote.                                                           |
| `framework` | No repository. Runs `install:`, and adopts nothing: the framework puts its files wherever it likes.                                       |

### Repository sources: `skills`, `plugin`, `plugins`

```yaml
- name: ruby-marketplace
  type: skills
  repo: https://github.com/hoblin/claude-ruby-marketplace
  path: plugins
  include_skills: /\A(rspec|activerecord)\z/
```

- `repo` is any URL `git clone` accepts, HTTPS or SSH.
- `path` is the directory inside the repository to install from.
- The clone stays in `.sources/<name>`, so the next run is a `git pull` and you can see exactly which commit is installed.

### Command sources

```yaml
- name: quota-axi
  type: command
  install: npx skills add kunchenguid/quota-axi --skill quota-axi --yes
  adopt: [skills, plugins]   # the default; name one to take only that half
```

- **No shell.** The line is split into words and run directly, so a stray quote or `$HOME` means nothing, and pipes and redirects do not work. Put those in a script and call the script.
- **It runs inside `.sources/<name>`,** which is first made a git repository of its own, so an installer with a `--local` flag configures that directory rather than walking up into something else.
- **It runs once.** A command whose directory already exists is left alone, because `npx` re-downloads on every run. `install --refetch` wipes `.sources`, which runs it again.
- **What it wrote is installed like a clone.** Skills and bundles under `.claude/` or `.agents/` in that directory go into `skills/` and `plugins/`. `path` narrows that to one directory, and `adopt:` takes only skills or only plugins.

> [!WARNING]
> Never pass a global flag. `npx skills add … -g` writes into `~/.claude/skills`, where nothing records where it came from, no filter narrows it, and tightening a filter never takes it back. Without `-g` the same command writes `.claude/skills/<name>` inside `.sources/<name>`, an ordinary source tree that everything in this document applies to.

### Framework sources

```yaml
- name: firstmate
  type: framework
  install: git clone --depth 1 https://github.com/kunchenguid/firstmate firstmate
```

A framework is a command that installs more than skills or plugins: a whole agent distribution, a set of hooks, files across `~/.agents`. It runs the way a command source does (no shell, inside `.sources/<name>`, once until `--refetch`), but agent-sync adopts nothing from it and so prunes nothing either. `repo`, `path`, `adopt` and the filters are refused on a framework. agent-sync gives the fewest guarantees about this type: what the command does is between you and its author.

[firstmate](https://github.com/kunchenguid/firstmate) has no installer: the clone is the distribution, and you start your agent from inside it (`~/.local/share/agent-sync/.sources/firstmate/firstmate`). It ships projects through [no-mistakes](https://github.com/kunchenguid/no-mistakes), which the example lists under `executables:`.

## Narrowing a source

| Key               | Effect                                                    |
| :---------------- | :-------------------------------------------------------- |
| `include_skills`  | Install only the skills whose name matches.               |
| `exclude_skills`  | Install every skill except those whose name matches.      |
| `include_plugins` | Install only the bundles whose name matches.              |
| `exclude_plugins` | Install every bundle except those whose name matches.     |
| `adopt`           | `[skills]`, `[plugins]` or both (`command`, `plugin`, `plugins`). |

- **Values are regular expressions.** The slashes are optional; `/re/i` and the `m` and `x` flags work. Anchor whole names with `\A` and `\z`, because a bare `tdd` also matches `tdd-helper`.
- **Matched against the installed name**, the `skills/<name>` or `plugins/<name>` you would look for, not the path inside the source.
- **Both keys of a pair may be set, and order decides.** Rules apply top to bottom, the last match wins, and a name nothing matches gets the opposite of the first rule. `include_plugins: /.*/` followed by `exclude_plugins: /\Aruby-lsp\z/` takes every bundle but that one.
- **Neither pair reaches inside a bundle.** The skills pair decides which skills fan out into `skills/`; the plugins pair decides which bundles are copied. A bundle stays whole.
- **Tightening a filter takes things back.** The next run removes what it installed last time and no longer installs, and the link step sweeps the dangling links out of `~/.claude/skills`. `skills/` converges on what the file says.

## Saying which agents a source is for

| Key              | Effect                                                 |
| :--------------- | :----------------------------------------------------- |
| `agents`         | Only for these agents.                                 |
| `exclude_agents` | For every agent in the `agents:` block except these.   |

- **One or the other**, never both on one source.
- **Leaving both out means portable.** Most sources are, so the vendor-locked source is the one that has to say so.
- **Names are matched against the `agents:` block.** A source no configured agent would read is skipped and reported, and what it installed before is removed, because being for nobody here is a decision.
- **A source that could not be fetched keeps what it installed.** A network that was down is not an instruction to uninstall anything.

## Checking what is installed

```bash
agent-sync list                     # every source, its filters, and what it installed
agent-sync agents                   # which agents are here, and the install line for the rest
agent-sync executables              # the same, for executables
agent-sync install --dry-run        # what every step would do, touching nothing
```
