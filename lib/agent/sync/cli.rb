# frozen_string_literal: true

module Agent
  module Sync
    # Every command `agent-sync` and `nsync` answer to.
    module CLI
      extend Dry::CLI::Registry

      Dry::CLI::Help.configure do
        title "agent-sync"
        description "Create and manage this machine's agentic environment: coding agents, executables, " \
                    "skills and plugins, from one configuration file."
        epilogue "https://github.com/kigster/agent-sync"

        # A pseudo-terminal can report 0 columns; fall back to 80 then.
        columns = IO.console&.winsize&.last.to_i
        columns = 80 if columns < 40
        width [columns - 6, 120].min
        exit_code_without_arguments 0

        styles do
          heading :bold, :cyan, case: :UPPERCASE
          usage :yellow
          example :yellow
          option :green
          example_comment :bright_black
        end
      end

      register "install", Install
      register "refresh", Refresh
      register "list", List
      register "agents", Agents
      register "executables", Executables
      register "examples", Examples
      register "config" do |config|
        config.register "install", Config::Install
        config.register "edit", Config::Edit
        config.register "validate", Config::Validate
      end
      register "version", Version, aliases: ["-V", "--version"]
      register "completion", Dry::CLI::Autocomplete::Command[self, program_name: "agent-sync"]
    end
  end
end
