# Agent-Sync Configuration

Agent-Sync is a tool that's meant to grab other tools, plugins, skills, coding agents that you prefer to use, and install the into `~/.agents`, symlink them into `~/.claude` and so on. 

It's pretty flexible and considering the main configuraton file (what this document is about) is meant to be edited heavily by each user, it's pretty relaxed as far as security goes. 

Whatever would run when you are ready to run `bin/install` will execute only what's in the `configuration.yml` and nothing else.

So let's dive into this `configuration.yml`, which by default is symlinked to the `configuration.example.yaml`, and that file is what I use personally.

> [!WARNING]
> 
> It is your responsibility to review this file and ensure it does not have anything that might overwrite, or clobber your existing stuff. If in doubt, make a backup of your `~/.claude`, `~/.agents` and other similar directories.

## Configuration File

`configuration.yml` defines what Agentic features will be installed on this machine: which coding agents, and which skills and plugins.  

This repo comes with it's own set of skills that you might find useful (or not). They are installed by the default.

## Editing Configuration File

1. Remove the symlink `configuration.yml` if it exists.
2. Copy `configuration.example.yml` to `configuration.yml`. 
3. The installer script `exe/install-sources` reads only the `configuration.yml`.
4. NOTE: if `configuration.yml` is missing, running `script/install-sources` would first make `configuration.yml` for you, and then should stop so that you can read it and edit before it installs anything.

## Prerequisites

We strongly recommend having [Homebrew](https://brew.sh) pre-installed:

```bash
/bin/bash -c \
  "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

After that, don't forget to add to your dotfiles the following line:

```bash
eval "$(<homebrew prefix path>/bin/brew shellenv)"
```

where `<homebrew prefix path>` is where your homebrew is installed. If `brew` is in the `$PATH`, you can run `brew --prefix` to get it.

## How the Installer Use configuration

When you run `agent-sync install`

Add a repo to the configuration instead of installing it by hand. `exe/install-sources`:

1. clones it into `.sources/<name>` (git-ignored, kept for `git pull` reuse and to record exactly which commit is installed), then
1. installs its content into `skills/` or `plugins/`. Both are git-ignored and fully regenerable from this file plus `src/skills/`.

`-f` wipes `.sources` and re-clones everything fresh. That is the whole answer to "these skills went stale and I can't even tell where they came from."

```mermaid
flowchart TB
  C[configuration.yml] --> I[just install OR exe/install-sources]
  I --> A[agents: binaries]
  A --> E[executables:]
  E --> S[sources]
  S --> SRC[.sources/name]
  SRC --> SK[skills/]
  SRC --> PL[plugins/]
```

## Agents

The top-level `agents:` block lists the coding agents themselves.

- **`installer:`** is the vendor's own install line, verbatim from their install page. Unlike a source's `install:`, it goes through a shell, because that is what a `curl … | sh` is.
- **`exists:`** says whether the agent is already here, in the vendor's own terms. Any command line works; exit 0 means installed, and the installer is skipped.
  - Left out, the check is the default one: is something named `name` on `PATH`?
  - That is right for a CLI installed under its own name, and wrong for a binary named differently from the thing, one that lives outside `PATH`, or one where being on `PATH` is not the same as being set up.
- **`-f`** runs the installer anyway, whatever the check answered.

A bare `exe/install-sources` installs this block, then `executables:`, then the sources. Binaries come first because a source's `install:` line may well be one of them: `bt setup skills` cannot run on a machine with no `bt`.

```bash
exe/install-sources agents            # what is configured, and what is installed
exe/install-sources agents install    # install the ones that are missing
```

This list is also what `agents:` on a source is matched against (see [Saying which agents a source is for](#saying-which-agents-a-source-is-for)).

## Source types

| Type        | What it installs                                                                                                                                                                          |
| ----------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `skills`    | Every subdirectory under `path` (the repo root if omitted) becomes its own `skills/<dir-name>`.                                                                                           |
| `plugin`    | `path` becomes `plugins/<name>`, one bundle. If the bundle has its own `skills/` subdirectory, each child is also symlinked into `skills/<dir-name>`: a plugin's skills are still skills. |
| `command`   | No repository. Runs `install:` with its working directory inside `.sources/<name>`, then installs the skills and plugin bundles that turned up there.                                     |
| `framework` | Installs a set of files as it pleases across `~/.agents`. agent-sync gives the fewest guarantees about these.                                                                             |

## Command sources

A command source, in full:

```yaml
- name: quota-axi
  type: command
  install: npx skills add kunchenguid/quota-axi --skill quota-axi --yes
  adopt: [skills, plugins]   # the default; name one to take only that half
```

- **No shell.** The command line is split into words and run directly, so it does what it looks like it does, and a stray quote or `$HOME` means nothing. Pipes and redirects are therefore out. If you need them, put them in a script and call the script.
- **It runs once.** `npx` re-downloads on every invocation and this script runs several times a day, so a command whose output is already in `.sources` is left alone. `-f` wipes `.sources`, which is how you run it again.

> [!WARNING]
> Do not pass a global flag. `npx skills add … -g` writes into `~/.claude/skills`, outside this repo, where nothing records where it came from, no filter narrows it, and tightening one never takes it back.
>
> Dropping `-g` makes the same command write `.claude/skills/<name>` inside `.sources/<name>`, an ordinary source tree that everything below applies to. That is the whole trick.

## Narrowing a source

For a source that carries more than you want:

| Key               | Effect                                                                      |
| ----------------- | --------------------------------------------------------------------------- |
| `include_skills`  | Install only the skills whose name matches.                                 |
| `exclude_skills`  | Install every skill except those whose name matches.                        |
| `include_plugins` | Install only the plugin bundles whose name matches (`plugin` or `command`). |
| `exclude_plugins` | Install every bundle except those whose name matches.                       |

- **One or the other per kind**, never both on the same source. A source that both allows and denies is a question with no defensible answer, so the run stops.
- **Matched against the installed name**, the `skills/<name>` or `plugins/<name>` you go looking for, not the path inside the source. A category tree is that repo's filing decision, not yours.
- **Regular-expression syntax.** The slashes are optional and only make the value read as a regular expression. `/re/i` and the `m`/`x` flags work too.
- **Anchor whole names** with `\A` and `\z`: a bare `tdd` also matches `tdd-helper`.
- **Tightening a filter takes skills back.** The next run unlinks whatever it installed last time and no longer installs, so `skills/` converges on what this file says rather than accumulating.
- **Neither pair reaches inside a bundle.** The skills pair governs the fan-out into `skills/`; the plugins pair governs which bundles get copied. A bundle stays whole because it is one unit with its own manifest, and half a plugin is not a smaller plugin.
- On a one-bundle `type: plugin` source, `exclude_plugins` and `adopt: skills` say the same thing: take its skills and leave the bundle.

## Saying which agents a source is for

| Key              | Effect                                               |
| ---------------- | ---------------------------------------------------- |
| `agents`         | Only for these agents.                               |
| `exclude_agents` | For every agent in the `agents:` block except these. |

- **One or the other**, for the same reason as the filter pairs.
- **Leaving both out means portable.** Most sources are, and portability is what this repo is for, so the vendor-locked source is the one that has to say so.
- **Names are matched against the top-level `agents:` block.** A source that no agent there would read is skipped, and the run says so, rather than installing skills nothing on this machine can load.
- **A skipped source is pruned**, the same as a tightened filter, since being for nobody here is a decision rather than a failure.
