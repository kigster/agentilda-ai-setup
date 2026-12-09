# frozen_string_literal: true

require "dry/cli"
require "dry/cli/help"
require "dry/cli/ui"
require "dry/cli/autocomplete/command"
require "zeitwerk"

# Namespace shared with the agent-lock gem.
module Agent
  # The agent-sync gem: one command line, `agent-sync` (also `nsync`), that a
  # human runs to create and manage a machine's agentic environment.
  module Sync
  end
end

loader = Zeitwerk::Loader.for_gem_extension(Agent)
loader.inflector.inflect("cli" => "CLI")
# Named after the gem so `require "agent-sync"` works; it defines no constant.
loader.ignore(File.expand_path("../agent-sync.rb", __dir__))
loader.setup
