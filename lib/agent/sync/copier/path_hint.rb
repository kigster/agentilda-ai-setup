# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # Says how to put ~/.agents/bin on PATH when it is not there.
      #
      # AGENTS.md names agent-lock and its siblings by their full ~/.agents/bin
      # path, so nothing depends on PATH. They are still nicer to type when it
      # is there, which is worth one line at the end of an install and never
      # worth editing an rc file. Kept out of {Copier#call} so the command can
      # print it last, after the linking step, where it is seen.
      class PathHint
        # @param paths [Paths]
        # @param reporter [Reporter]
        # @param path [String] the PATH to check, usually ENV["PATH"]
        def initialize(paths:, reporter:, path: ENV.fetch("PATH", ""))
          @paths = paths
          @reporter = reporter
          @path = path
        end

        # @return [Array<String>] the directories worth having on PATH that are not
        def missing = [File.join(paths.agents, "bin")].reject { path.split(File::PATH_SEPARATOR).include?(it) }

        # @return [void]
        def call
          return if missing.empty?

          reporter.say
          reporter.say(reporter.paint("Not on PATH", 1))
          missing.each do |dir|
            shown = dir.start_with?("#{paths.home}/") ? "$HOME#{dir.delete_prefix(paths.home)}" : dir
            reporter.note(%(#{shown}   #{reporter.paint("add to your shell rc:", 2)}   export PATH="#{shown}:$PATH"))
          end
          reporter.say
        end

        private

        # @return [Paths]
        attr_reader :paths

        # @return [Reporter]
        attr_reader :reporter

        # @return [String]
        attr_reader :path
      end
    end
  end
end
