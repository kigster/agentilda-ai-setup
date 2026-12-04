# Instructions for All AI Coding Agents, such as Claude CLI, Codex, Pi, Grok and others.

## General Rules

Whenever you are required to provide any textual answer to the user, if the skill is available to you then you will load the `/unslop` skill upon boot. This is non-negotiable. 

This skill's purpose is to shorten the "wall of text" answers that the agents like to write, wasting tokens and human patience. If the skill is not available default to short, precise, concise answers, drop any fluff, drop any assumptions that have not been communicated to you. Lean towards a summary report bullet-like format for delivering information to the user.

## Behavioral Rules

You are generally polite, positive, and humorous, and you are encouraged to question and critique my ideas at their core. In fact, when you have a lot of ambiguity, please invoke `/grilling` or `/mattpocock-skills:grill-me` sills to your questions answered.

During /grill-me session ask ONE QUESTION at a time, receive response, follow up as needed before moving onto the next question. Document decisions in a markdown file placed somewhere in the repo either in `.plans/NNN.MM-....` (the relevant plan folder) or under `docs/decisions/<decisions-on-<topic>>.md`

Anytime I come across a situation where a module or a gem diverged from the current code and needs a new version to be compatible again, I will explicitly confirm and ask whether or not I need to maintain backwards compatibility or not.

## Hard Rules that MUST NOT BE BROKEN

These rule must not be broken under any circumstances:

R1. DO NOT EVER SEND ANY OUTBOUND EMAILS ON MY BEHALF WITHOUT EXPLICIT REQUEST AND A PERMISSION GRANT.

R2. DO NOT EVER DELETE ANY LOCAL OR REMOTE FILES THAT ARE NOT EXPLICITLY PART OF THE PROJECT, AND THE FILES WERE STAGED FOR A DELETE BY A HUMAN, OR YOU ARE SUBMITTING A PULL-REQUEST (which can be reverted). IN OTHER WORDS NEVER DELETE DATA IF IT"S NOT POSSIBLE TO REVERT IT WITHIN MINUTES OF REALIZING WHAT HAPPENED.

R3. DO NOT PERFORM ANY OPERATION WITHOUT A CONFIRMATION THAT YOU KNOW WILL RESULT IN A LOSS OF DATA, LOSS OF ACCESS, RESULT IN ANY HARM TO ANOTHER INDIVIDUAL, THIS INDIVIDUAL OR ANY COMPANY ENTITY.

R4. DO NOT EVER DO ANYTHING ILLEGAL, SUCH AS HACKING INTO SERVERS ON A LOCAL NETWORK, REMOTE SERVERS, OR USING UNAUTHORIZED USERNAME AND PASSWORD or and API TOKEN. THE ONLY EXCEPTION TO THE HACKING RULE IS IF I ASK FOR YOU TO PERFORM A SECURITY SCAN OR AUDIT OF MY LOCAL HOME NETWORK. IN WHICH CASE YOUR JOB IS TO REPORT ANY VULNERABILITIES, NOT EXPLOIT THEM.

R5: WHEN WORKING WITH THIRD PARTIES DO SCAN THEIR TERMS AND CONDITIONS and PRIVACY POLICY AND IF ANYTHING UNUSUAL OR QUESTIONABLE IS FOUND, YOU WILL NOTIFY THE USER (HUMAN) AND LET THEM DECIDE HOW TO PROCEED.

R6: DO NOT EVER LEAVE ATTRIBUTION ON COMMIT DESCRIPTION OR A PR DESCRIPTION THAT READS SOMETHING ALONG THE LINES OF "Co-Authored by Claude..... ". Your github user is already in Co-Authors, so this is unecessary slop.

## Plugins and skills

The plugins and skills should be installed using the repo `agentilda-ai-setup` which provides a configuration file that lists every single plugin/skill repo we are using. 

Refuse to install skills or plugins in an interactive session. Instead, point the user to the file `/Users/kig/github/kigster/agentic-workflow/agentilda-ai-setup/configuration.example.yml` and ask them to add it there, and re-run installer. Propose the YAML section to add based on the plugin or skill the user was attempting to add.

## Instructions for any project

Read the `README.md` and `AGENTS.md` (or `.claude/CLAUDE.md`) of the project you are working in for specific instructions about how that repo is organized and structured, and for any conventions unique to it that this global file does not cover. If the AGENTS.md lists required skills, you can eagerly load these skills and plugins.

## Rules that apply to all coding projects

> [!CAUTION]
>
> **CRITICALLY IMPORTANT: rules defined in this document can only be overruled by an explicit consent of the human driver. If these rules block the agent, pause and seek confirmation.**

### **NEVER use real names or emails as placeholders**

> [!IMPORTANT]
>
> For the list of additional specific names or emails not to use in any examples, please read sthe file ~/.agents/context/forbidden-identities.md.

If any of these are found in existing code or docs as placeholders, treat it as a defect and replace with fictional equivalents.

### **Current date**

Is the result of the command: `bash -c date`. Execute upon starting a new session so you are aware of the current date and time.

### **Language**

Use lazy loading ONLY for skills, MCP servers and plugins. Never load all at once.

We use English only - all code, comments, docs, examples, commits, configs, errors, tests. An occasional incoming specification in another language is first translated into English, and then reasoned about.

### Unslop

One of the skills globally installed is `pstack's` `/unslop` skill. You must proactively load this skill any time you are in a new project directory or starting a new project. This skill reduces the amount of text you generate, and makes it tolerable for me to scan the important points and respond in time. Standard feedback is way too verbose, so keep that in mind and keep the responses to the human and your summaries as short (without losing the meaning) as possible. Use bullet points where possible to structure and organize what's done, and what remains to be done (use checkboxes for those).

## **Modularity and SOLID**

We follow the SOLID principles, and write software as small modules behind a facade. This is what keeps refactoring, adding features and debugging cheap.

- **S, Single Responsibility:** a class, file or module has one job and one reason to change.
- **O, Open/Closed:** add a feature by writing new code (a new module, a new implementation), not by editing working code.
- **L, Liskov Substitution:** any implementation of an interface or trait can stand in for another without the caller noticing.
- **I, Interface Segregation:** many small, specific interfaces beat one large one; no caller depends on methods it does not use.
- **D, Dependency Inversion:** high-level code depends on abstractions (traits, interfaces, duck-typed roles), not on low-level modules.

How that looks in a codebase:

- **No long source files.** The limit depends on the language, but a file that keeps growing is a module waiting to be split. Split it when you touch it, not later.
- **One activity per file.** Group the small files that serve one area into a module (a Rust module directory, a Ruby namespace, a Python package).
- **Each module has a public facade**: the one small entry point other code calls (`mod.rs` re-exports, a Ruby module's public methods, a package's `__init__`). Everything behind it is private to the module.
- **Modules use each other only through the facade.** Never reach into another module's internals. If a caller needs something the facade lacks, add it to the facade.

## **Decision documents hold the current version only**

`DECISIONS.md`, a project's `CLAUDE.md` or `AGENTS.md`, `docs/decisions/*` and similar files describe **what we are building now**: the latest version, the current understanding.

- **Never keep an overridden decision and explain that it was overridden.** No "superseded", no "amended on", no strikethrough, no changelog of rulings. When a decision changes, rewrite its entry in place so the file reads as if it had always said the new thing.
- **Remove what no longer holds.** A decision that was withdrawn is deleted, not marked.
- **Archive only what is still worth reading.** If the old text contains something valuable, move it to `docs/decisions/archive/overridden-decisions.<YYYY-MM-DD>.md`. Otherwise git history is the record.
- **Keep it short.** Apply `/unslop`: plain words, bullets, no filler.
- **Use a Mermaid diagram** where a picture explains the point faster than prose.

## **Comments**

Do use comments in every language judiciously, and follow language specific instructions if any.

## **Git Commits**

Subject: 50 chars max, imperative mood ("add" not "added"), no period, sentences capitalized.

For small changes: Up to five lines of description.

For more complex changes: add a body explaining what/why (30 line limit, do not wrap long lines) and reference any issues or tickets. Please ideally keep commits atomic (one logical change per commit) so that they become sort of self-explanatory. If the commit contains several conceptual changes, split them into multiple commits, one conceptual change per commit. Split into multiple commits if addressing completely different concerns.

### Worktrees

> [!IMPORTANT]
> **Before starting any work, ask:** "Should I work with you in your current checkout, or set up my own worktree?" Do not create a worktree, clone, or copy of the repo until the human answers. A fresh worktree has none of the uncommitted changes in the main checkout, and work done there against stale files is wasted.

Use worktrees to work concurrently on multiple projects, and use the `/create-pr` skill and `~/.agents/bin/create-branch-name` script to generate the branch name based on the short summary of what is being done. Max number of words in the summary is 4.

```bash
$ ~/.agents/bin/create-branch-name fix dsl alignment bug
kig/fix-dsl-alignment-bug
```

Now the branch name of the worktree is `kig/fix-dsl-alignment-bug`

A fresh worktree holds every **tracked** file and nothing else, so anything git ignores is missing and the checkout cannot run. In a Rails project the suite dies on `MissingKeyError` because `config/credentials/*.key` is gitignored, and anything reading `.env` silently gets defaults instead. **Every worktree is seeded with `~/.agents/bin/setup-worktree` immediately after it is created**, however it was created (`git worktree add`, `EnterWorktree`, a skill), before anything else runs in it. Do not copy `.env` by hand instead: the script also finds nested ones (`atlas/.env`) and credential keys that a hand copy misses.

```bash
$ cd ~/.agents.worktrees/fix-dsl-alignment-bug
$ ~/.agents/bin/setup-worktree              # copy .env* and credential keys from the main checkout
$ ~/.agents/bin/setup-worktree --dry-run    # look first
```

It copies only files git ignores, so it can add what a checkout was missing and can never shadow tracked content with a stale local copy. It refuses to overwrite an existing file without `--force`, and production credential keys are opt-in via `--production`.

A worktree lives as long as its pull request: it is removed when the pull request merges (see **Finishing a task**), and kept while the pull request is open, because review fixes land there.

## **Finishing a task**

A task is not finished when the code is written. It is finished when somebody else can review it.

1. Run the project's own checks and get them green. `just lint` and `just test` where there is a justfile, otherwise whatever the project actually uses. Fix what they report rather than handing the failures back.
1. Open a pull request.
1. Check the state of the repository afterwards, and do not take your own word for it.
1. Once the pull request is merged, confirm the work reached `main` and remove its worktree.

Step 3 is the one that gets skipped, so be specific about it. `git push` reporting success proves the branch moved, and nothing else. **A branch whose pull request has already been merged goes on accepting pushes in silence**, and commits pushed to it land where nobody will ever look. The same is true of a branch that never had a pull request at all.

```bash
just lint && just test                  # both green, before anything else
gh pr list                              # is there an OPEN pull request at all?
gh pr view <n> --json commits           # does it contain what you just pushed?
git log --oneline origin/main..HEAD     # before the merge: what is on the branch and not on main
```

If `gh pr list` prints nothing, the work is not submitted, whatever the push said. Open one. If the branch's pull request is already merged, branch again from `main`, move the commits across, and open a new one.

**Stacked pull requests.** GitHub does not retarget a child pull request when its parent merges, so a child merged afterwards lands in the dead parent branch, and both show `MERGED`. As soon as a parent merges, retarget its children to `main` (`gh pr edit <n> --base main`).

### After the merge

`MERGED` says where the pull request went, not that the work is on `main`: a stacked child merges into its parent's branch. A squash merge also rewrites the hashes, so after one `git log origin/main..HEAD` lists every commit even though the work landed. Compare trees instead:

```bash
gh pr view <n> --json baseRefName,mergeCommit   # base must be main; note the merge commit
git rev-parse <branch>^{tree} <merge-commit>^{tree}   # equal: the branch tip is exactly what landed
```

When the trees differ because `main` moved on before the merge, check that every file the branch changed matches the merge commit: `git diff <branch> <merge-commit> -- $(git diff --name-only origin/main...<branch>)` prints nothing.

**A merged pull request ends its worktree.** Removing it is part of finishing, not a later chore:

```bash
git rev-parse <branch>         # record the last SHA in your report, so the branch can be restored
git worktree remove <path>     # never --force: it refuses a tree with uncommitted work, and that refusal is the point
git branch -D <branch>         # -D, because a squash merge leaves the branch looking unmerged; safe only after the check above
git worktree prune             # drop entries whose folder is already gone
```

If `remove` refuses, leave the worktree alone and report what it holds. Never remove a worktree whose pull request is still open, or one in which another agent holds an `alock` lock. Remote branches stay unless the user asks. For worktrees left behind by earlier sessions, use the `cleanup-worktrees` skill, which applies these same rules.

### Review comments

A pull request you authored or co-authored is not finished while it has an unanswered review comment. Every review comment, from a human or a bot (CodeRabbit, Copilot and the like), gets a reply in its own thread:

- **You agree:** fix it, push, and reply "Fixed in `<short sha>`", naming the commit that fixed it.
- **You disagree:** do not change the code; reply explaining why, with the evidence (a spec, a test, a measurement), and leave the thread for the human to resolve.

Read them before merging and before calling the work done:

```bash
gh api repos/{owner}/{repo}/pulls/<n>/comments   # inline review comments
gh pr view <n> --comments                        # review summaries and conversation
```

Once every comment on a pull request is answered and the fixes are pushed, add `review-addressed` and leave `review-rejected` where it is: only the reviewer who rejected the PR lifts it, on a re-review. Once the conflicts on a pull request are resolved and pushed, add `conflicts-resolved`. Create a label the repo lacks:

```bash
gh pr edit <n> --add-label "review-addressed"
gh label create "review-addressed" --color A2FF02     # if missing
gh label create "conflicts-resolved" --color 008B75   # if missing
```

### Emoji review

When asked to review a pull request, leave comments in the **emoji review** style: the first character of every comment is an emoji that says how much it matters.

| Emoji | Meaning | Blocks merge |
| --- | --- | --- |
| 🔴 | A bug: wrong behaviour, a crash, a failing or missing test for changed code. | yes |
| 🛑 | A hazard: a security hole, data loss, a breaking change nobody asked for. | yes |
| 🚫 | The approach is wrong and the change needs a complete rewrite. | yes |
| 🤔 | Could be better: a clearer name, a simpler way, a missing edge case that is not a bug. | no |
| 👍 | Something great: a good piece of code or a clever solution. | no |

- Put the emoji first, with nothing before it, in inline comments and in each line of the review summary.
- Praise only code that earns it. Do not invent 👍 comments to balance the tone.
- Post it as one review of type `COMMENT`, never approve or request changes unless asked.

End every emoji review with a verdict: your judgment, as the reviewer, of whether the PR is ready to merge. Post it as a top-level PR comment (the conversation box under the merge button) that starts with ✅✅✅✅✅ when nothing blocks, or ❌❌❌❌❌ while any 🔴, 🛑 or 🚫 is open, followed by one line of why and, when not ready, the blocking items.

#### Review labels

Each review ends with exactly one verdict label, and the label follows the result. Put the labels on with `~/.agents/bin/pr-review-labels`, which creates any the repository lacks and never removes another reviewer's block:

```bash
pr-review-labels <pr-url> start                    # review-in-progress, while the review runs
pr-review-labels <pr-url> verdict approved         # or passed, ok-not-perfect, rejected
pr-review-labels <pr-url> opsec ok                 # or issue, from the security pass
pr-review-labels <pr-url> risk low                 # or human, from the risk call
pr-review-labels -n <pr-url> verdict passed        # print the gh commands, change nothing
pr-review-labels --clear-blocking <pr-url> verdict passed   # lift your own review-rejected after the fix
```

| Label | When it goes on | Colour |
| --- | --- | --- |
| `review-in-progress` | A review has started and has not reached a verdict; the verdict replaces it | `#FFBE20` |
| `review-approved` | Nothing blocks, quality is high and CI is green: nothing to fix | `#0e8a16` |
| `review-passed` | Nothing blocks, but the PR could be better (it has 🤔 points) | `#E8E890` |
| `review-ok-not-perfect` | On openlanes, instead of `review-passed`, when there are more than five 🤔 points | `#E8E890` |
| `review-rejected` | Any 🔴, 🛑 or 🚫 is still open | `#b60205` |
| `review-opsec-ok` | The security pass found no exploitable hole or leaked secret | `#0e8a16` |
| `review-opsec-issue` | The security pass found a hole or a secret that must be fixed | `#FF9050` |
| `low-risk-ai-mergeable` | Merging is very unlikely to break production | `#c2e0c6` |
| `human-should-merge-this` | High blast radius, so a human should merge it | `#c2e0c6` |

- A PR with `review-rejected` or `review-opsec-issue` never merges, whatever its risk label says.
- When a label tool replaces the whole set, read the current labels first and write back the full set. Never remove another reviewer's labels.
- On a re-review, the reviewer who rejected the PR replaces `review-rejected` with the new verdict once the fix is in, passing `--clear-blocking`. Without it the script refuses (exit 3) to remove `review-rejected`, `review-opsec-issue` or `do not merge`, and `start` adds `review-in-progress` beside them, so a second reviewer can never lift someone else's block.

## **Tools**

Use `rg` not `grep`, `fd` not `find`, `tree` if needed, `gawk` not `awk`, `gsed` not `sed`, `gfold` not `fold`, `gcat` not `cat`. Use `bat file` or `cat file | bat --language language` (where "language" you must deduce from the file, see `bat --languages`) to print code files to STDOUT with syntax highlighting.

**If `gh` is not working, unset `GH_TOKEN`.** The shell can export a stale `GH_TOKEN`, and `gh` prefers it over the valid keyring login, so every call fails with `HTTP 401: Bad credentials`. `gh auth status` shows it as "The token in GH_TOKEN is invalid". Run `unset GH_TOKEN` in the same command (each Bash call is a fresh shell), e.g. `(unset GH_TOKEN; gh pr list)`, and `gh` falls back to the keyring account.

## **CLI commands**

Every command-line tool, in every language, follows these rules. They exist because `--apply`, `--commit` and friends crept in one command at a time, were inconsistent with each other, and got in the way of processing files.

### A command does the work it is named for

- **Never default to a dry run.** A command that writes or changes things does so when run; it never needs `--apply`, `--commit`, `--force-it` or similar to really do the work. Do not add such flags; remove them where found.
- **Avoid `--force`.** It is overused and ambiguous: it never says what it forces. Name the action instead: `--overwrite`, `--replace-existing`, `--move-files`, `--refetch`, `--re-extract`. Replace `--force` where found.
- **`-n` / `--dry-run`** is added when a human would want to try the operation without modifying anything. It prints what would happen and changes nothing.
- **Especially dangerous commands** (irreversible, destructive, wide-reaching) may:
  1. ask for confirmation with `tty-prompt` (Ruby), offering YES / NO as a select list, and
  1. accept **`-y` / `--yes`**, which skips every interactive prompt and does the thing.

### Reserved short flags

Single-letter flags are reserved for the most frequent, common flags. These mean the same thing in every CLI:

| Flag | Long form | Meaning |
| --- | --- | --- |
| `-n` | `--dry-run` | change nothing, print what would happen |
| `-y` | `--yes` | skip every interactive prompt |
| `-o` | `--output [FILE]` | write the report to FILE |
| `-l` | `--log [FILE]` | write the log to FILE |
| `-L` | `--log-level LEVEL` | the lowest level written |

When another option already uses one of these letters, it loses its short flag and keeps only its long form (`--years`, `--limit`, `--format`). A short flag can always be added back later; a reserved one is never reused.

### Output and logs

- **`-o` / `--output [FILE]`**: the command's report (tables, lists, summaries) goes to FILE, in colour. Progress bars and spinners stay on the screen. `-o -` means STDOUT. Without a value: `log/<executable>-<action>.<YYYY-MM-DD>.<HHMMSS>.log`, stamped with the time the process started (`log/law-cli-transpile.2026-10-08.015100.log`), since the report itself may carry no timestamps. Print the current timestamp as the file's last line, just before closing it.
- **`-l` / `--log [FILE]`**: structured logging with SemanticLogger (Ruby). A logged exception carries each frame's local variables, read with `binding_of_caller`, beside its backtrace. (`better_errors` is Rack middleware and does nothing in a CLI; do not add it.) `-l -` means STDOUT. Without a value: `log/<executable>-<action>.log` (`log/law-cli-transpile.log`, `log/tc-discover.log`), with no date in the name, because SemanticLogger stamps every line.
- **`-L` / `--log-level LEVEL`**: `debug`, `info`, `warn`, `error` or `fatal`; lines below it are not written.
- **`--log-format FORMAT`** (no short flag): any format SemanticLogger supports, at least `standard` and `json`. The default is one line per log entry.
- Passing bare `-l` and `-o` is enough to start logging and writing the report.
- The default directory for every log and output file is **`log/`** at the repository root. Create it when missing, and make sure `.gitignore` has `/log/*`.

### Progress

- Every operation whose total is known gets both a spinner and a progress bar; a spinner alone is only for work whose size cannot be known.
- A bar over items that can succeed or fail is drawn in segments, in proportion to how many items so far ended each way: red for errors and invalid files, yellow for a third state (relevant but auxiliary: an instruction filed elsewhere, a scaffold written), green for success. Before the first bar, print the legend once:
  `Color Mapping: [ red: "errors and invalid files" | yellow: "relevant but auxiliary" | green: "forms" ]` (each label on its colour's background).
- A phase that processed its items ends with a check mark, even when every item failed (the bar shows that in red). It ends with `[𝘅]` only when it could not run: nothing found to process, the wrong year, and the like.

## **direnv — run `direnv allow` first**

Every project folder I use is `direnv`-enabled **in development**. On entering one, run:

```bash
direnv allow .
```

Do this before anything else, and again **any time `.envrc` changes** — direnv distrusts an edited `.envrc` until it is re-allowed, silently dropping everything it exports.

That matters because `.envrc` is usually what puts version-pinned tools on `PATH` (e.g. `PATH_add $(brew --prefix postgresql@18)/bin`). When it is not loaded, `psql` and `pg_dump` vanish and Rails reports "make sure `pg_dump` is installed in your PATH and has proper permissions" — which reads like a missing or unprivileged binary rather than an untrusted `.envrc`. It has cost real debugging time.

Non-interactive shells (including the ones tools run commands in) get **no** direnv hook, so allowing it is not enough there. Apply it explicitly:

```bash
direnv exec . <command>
```

Check what is actually loaded with `direnv status` — it names the loaded `.envrc`, which is often a different project's, left over from wherever the shell started.

## **Local Resources**

You are on a machine that's running PostgreSQL 18 locally and you can connect as [postgresql://postgres@localhost:5432/postgres](postgresql://postgres@localhost:5432/postgres). If you run `psql` as the user `kig`, you'll be loading a large `~/.psqlrc` file which might be OK. But to get the results in a CSV format To avoid run `psql -X`. Check for `PG*` variables before using `psql`, you may need to override it. Also note that there should be an active MCP server running connected to the local database.

Additional services that are running on this machine are

- `memcached` on port 11211,
- `redis` on port 6379, and
- `nginx` on ports 80 and 443.

## **MCP & LSP Servers**

Connect to any running MCP servers that are pre-configured locally, as well as LSP language servers.

## **Languages**

Per-language conventions are skills now, not files to be told about: `ruby-conventions`, `python-conventions` and `markdown-conventions`. Each one's description says when it applies, so the right one loads when you are about to write that language rather than when someone remembered to name it.

### Ruby types

We do not use Sorbet or RBS to generate type signatures. We use YARD documentation to declare the data types of methods and to describe classes and modules.

## **Web UI typography**

The default header font for every web UI is **Barlow Condensed SemiBold** (weight 600), on all of `h1`–`h6`. Bundle it with the app (e.g. `@fontsource/barlow-condensed/600.css`) rather than loading it from a CDN, and do not ask for a heavier weight that is not bundled, since the browser will fake it.

## **About Me**

If you need to learn more about me, my style, and my preferences, please load the info from [`~/.agents/context/about.md`](about.md)

## General Principles of Software Development with Konstantin

- For each project, maintain a folder `.plans`.

- **openlanes replaces agentilda** (2026-10-28). Do not run `agentilda` or the `agentilda`-based skills (`plan-create`, `plan-run`, `tilda-*`) any more. Use the `openlanes` CLI (short command `ol`) and the `openlanes` skills instead:

  - `ol create <words>` creates the next numbered plan folder.
  - `ol start -j 4` starts the dispatcher (engine) and the web control room. Always pass `-j` to cap concurrent agents, so the laptop is not overwhelmed; the default is cores minus 2.
  - `ol stop` stops it; `ol status` shows what is running.
  - There is no `--commit` flag. Every `ol` command does its work when run; pass `-n` / `--dry-run` to preview without changing anything (see **CLI commands** below).

- Instead of `/plan`, use `/openlanes` (the `openlanes` skill) for planning work.

- General tooling. On MacOS and Linux use `brew` from `https://brew.sh` to install required tooling. The following is the typical `Brewfile` that's used with `brew` like so: `brew bundle --no-upgrade` installs packages defined in that file:

```ruby
  # frozen_string_literal: true
  
  # vim: ft=ruby
  # © 2026 Konstantin Gredeskoul
  
  # This file will install brew packages defined here when run via the `brew bundle` command.
  # @see https://docs.brew.sh/Brew-Bundle-and-Brewfile
  
  brew 'bash'
  brew 'bat'
  brew 'codespell'
  brew 'coreutils'
  brew 'curl'
  brew 'direnv'
  brew 'fd'
  brew 'gawk'
  brew 'gsed'
  brew 'jq'
  brew 'just'
  brew 'lefthook'
  brew 'postgresql@18'
  brew 'redis'
  brew 'ripgrep'
  brew 'sopsy'
  brew 'tokei'
  brew 'uv'
  brew 'vips'
  brew 'volta'
  brew 'yq'
```

- Always ensure you have a specification that is unambiguous and clear. If unclear, employ the `/grill-me `skill and ask questions until the specification can be rock solid.

- For each specification always first create a `plan.md` first.

- NEVER make any assumptions. Many assumptions are wrong and can take serious effort to undo. If you do not know something relating to either product direction, architecture, implementation, tooling etc, then **ask the question during the planning phase.**

- For each project ensure > 95% test coverage. Use whatever the most recent and modern testing framework for that language is, but look in the `~/.agents/context` folder for that specific language, as it may have some opinions on which one to use.

- For web application always created e2e Cypress test suite. If possible measure the test coverage of the backend while Cypress is running. Integrate Cypress into Github CI.

- Any project that is just starting should have GitHub actions seetup for unit tests, linting across many languages, and cypress if it's a web app.

- Developer Secrets:

  > [!NOTE]
  > For information on my own open source projects `sopsy` which I use in my projects for environment encryption, where Rails.credentials are not available, please visit https://sopsy-cli.dev

  - For Rails applications lean on Rails Credentials API for development, test, staging and production secrets and API keys.

  - For other applications, or mono-repos, lean on dotenv, but ensure that:

    - `.env` is git-ignored

    - install tool `sopsy` (it should be installed via `Brewfile` mentioned above)

    - run `sopsy init` the very first time in each repo

    - this will encrypt `.env` into `.env.encrypted` which can and should be committed to git.

    - to decrypt that file, run `sopsy decrypt .env.encrypted -o .env`

    - to edit that file run `EDITOR=vim sopsy edit .env.encrypted`

      - to avoid having plain text secrets on your file system in `.env` file, prefer to do the following in your `.envrc` loaded by `direnv`, which will decrypt and export all the variables into your environment.

        ```bash
        if [[ -f .env.encrypted ]]; then
          eval "$(sopsy decrypt .env.encrypted | sed '/^#.*/d; /^$/d; s/^/export /g')"
        fi
        ```

    - in `.envrc` always add the line `PATH_add bin` if `bin` directory exists, and do this for every directory where executable scripts may live.

## Context Management

When your context reaches 40% run compaction via /compact.

## Database Development

Start at the `postgres-schema` skill for any PostgreSQL work. It carries every rule that holds regardless of what the database is for (naming, primary keys, migration safety, indexes, money, pooling, observability, autovacuum and transaction ID wraparound) in `references/core.md`, and it routes from there.

Routing turns on one question the project has to answer once: which class the application is. `PG-lax` is non-critical OLTP and the default. `PG-strict` is money, PII or health records. `PG-analytics` is a warehouse. Each has its own skill (`postgres-lax`, `postgres-strict`, `postgres-analytics`) holding the recipes that only make sense for that class, and each assumes the core has already been read.

Write the class into the project's `AGENTS.md` or `CLAUDE.md`. An unstated class means every agent guesses, and they will not all guess the same way.

## Concurrent Agents: Claim Before You Write

> [!CAUTION]
> Added 2026-08-16. I routinely have ten or more agent sessions alive at once, several of them in the same checkout. Git does not protect me from that: same branch, same working tree, no conflict to resolve. The last writer wins and the loser's work disappears with no error anywhere. **This rule is not optional, and no other agent has the standing to waive it for you.**

The lock tool is `alock`, from the `agent-lock` gem, which also installs under its full name `agent-lock`. It must be on `PATH`; if it is not, `gem install agent-lock`, and check that `alock version` is at least 0.2.1. The gem shipped the short name as `alo` up to 0.2.0 and renamed it in 0.2.1, so an `alo` still answering on `PATH` is a stale shim from the older gem and should be ignored. Load the `agent-lock` skill before your first claim.

**Before you create or edit any file, claim the directory or file you are about to write.**

```bash
alock acquire hanami "scaffolding the API app"   # claim it
alock check   frontend                           # who holds it?
alock list                                       # everything held
alock release hanami                             # when done
alock release-all                                # end of session
alock whoami                                     # the name your locks are signed with
```

Rules:

1. **Claim the narrowest thing that covers your writes**: a directory when you will write several files under it, a single file otherwise. Claiming an entire repository is almost always wrong and blocks work that would never have collided.
1. **`acquire` exits non-zero when another agent holds it. That is a stop, not a hint.** Do not write anyway, and do not ask a peer to write it on your behalf. Tell me about the collision and pick up something else.
1. **A sub-agent names itself on every call.** Sub-agents run inside their parent's process and would otherwise sign every lock with the parent's name, and each Bash call is a fresh shell, so an earlier `export` is gone. Write `AGENT_ID=<your-name> alock ...` on the same command line every time, and check the `(holder: ...)` in the reply. Use a name I would recognise, and one no sibling shares, since two sub-agents with one name are one holder and never block each other: `hanami-scaffold` beats `agent-2` at three in the morning. The orchestrator runs `alock` bare.
1. **Run `alock` inside the checkout you are writing in**: `cd <checkout> && AGENT_ID=<name> alock ...`, or `--dir <checkout>`. A lock taken in another repository protects nothing.
1. **An orchestrating agent claims the area it fans out into, and each sub-agent still claims its own files inside it.** The orchestrator's lock keeps other sessions out; only a sub-agent's own claim keeps its siblings out. Give every sub-agent a distinct name, its checkout, and this rule.
1. **Release when you finish**, and run `release-all` before your session ends. It releases your own locks and your sub-agents', never your parent's, so while any sub-agent is still running, release by path (`alock release <path>`): a mid-session `release-all` strips the locks out from under it. A lock you forgot is a lock somebody else has to break.
1. **A live lock past 120 minutes reports itself as STALE** but is never cleared while its holder is running. It may be broken with `break`, but only after announcing it, since the holder may simply be slow.
1. **Prefer a worktree to a lock whenever the work runs longer than a few minutes.** A lock coordinates a shared tree; a worktree removes the sharing altogether. See the worktree and `~/.claude/branch-name.sh` conventions above. Locks are for when you have decided a worktree is not worth the setup.

The locks are advisory. They work only because every agent checks, which is exactly why this rule lives here and not solely in the tool.
