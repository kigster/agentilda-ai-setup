# Tell 'just' to run bash so recipes can use bashisms and `set -euo pipefail`.
set shell := ["bash", "-c"]

repo    := 'git@github.com:kigster/agent-sync'
version := `ruby -r ./lib/agent/sync/version -e 'print Agent::Sync::VERSION'`

# The `-` matters: `rbenv init bash` prints human instructions ("skipping
# ~/.bash_login: already configured"), which eval then tries to run, and the
# recipe dies with "skipping: command not found". `rbenv init - bash` prints
# the shell code that is meant to be eval'd.
rbenv := 'eval "$(rbenv init - bash 2>/dev/null || true)"; '

# lib/, exe/ and spec/ are linted and tested from the root against the one
# Gemfile. CI runs the same two commands.
#
# Linted with RuboCop on relaxed.ruby.style plus rubocop-rake and
# rubocop-rspec; see .rubocop.yml.
bundle := rbenv + 'BUNDLE_GEMFILE=Gemfile bundle exec '

[no-exit-message]
recipes:
    just --choose
   

# print the project version
version:
    @echo {{ version }}

# Seed ~/.local/config/openlanes-configuration.yml, then open it in $EDITOR
init:
    {{ rbenv }} exe/agent-sync config install
    {{ rbenv }} exe/agent-sync config edit

# Install what the configuration lists into ~/.agents, then link it into ~/.claude
install *args:
    {{ rbenv }} exe/agent-sync install {{ args }}

# Pull every source and update ~/.agents; runs no installers
refresh *args:
    {{ rbenv }} exe/agent-sync refresh {{ args }}

# Install gems this repo depends on
install-gems:
    {{ rbenv }} gem install openlanes agent-lock -N

# Install gem dependencies only
bundle:
    {{ rbenv }} bundle --version >/dev/null 2>&1 || gem install bundler
    {{ rbenv }} bundle install

# Show what `just install` would assemble, copy and link, touching nothing
doctor:
    {{ rbenv }} exe/agent-sync install --dry-run

build: install

# Lint
lint:
    {{ bundle }} rubocop

# Lint and reformat, then reformat markdown — pass --fix or paths as arguments
format *args:
    {{ bundle }} rubocop -a {{ args }}
    /usr/bin/find . -name '*.md' -not -path './coverage/*' -not -path './.git/*' \
        -exec mdformat --wrap no {} \; -print

# Run the specs
test *args:
    {{ bundle }} rspec {{ args }}

# Run the specs with a coverage report
test-coverage *args:
    export COVERAGE=true; {{ bundle }} rspec {{ args }}
    @echo "open coverage/index.html"

ci: lint test-coverage

alias check-all := ci

# Remove generated artifacts
clean:
    #!/usr/bin/env bash
    set -euo pipefail
    find . -name .DS_Store -delete -print || true
    rm -rf coverage tmp/* .rspec_status

# Run all lefthook pre-commit hooks
lefthook:
    {{ bundle }} lefthook run pre-commit --all-files

# Tag v{{ version }}, publish the GH release, & refresh the Homebrew tap.
release:
    git fetch --tags
    git tag -f "v{{ version }}"
    git push -f --tags
    gh release delete -y "v{{ version }}" --repo {{ repo }} 2>/dev/null || true
    gh release create "v{{ version }}" --generate-notes --repo {{ repo }}
