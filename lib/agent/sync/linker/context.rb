# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # Everything one linking run's steps share: where things are, where to
      # report, what has been counted, and the two switches.
      #
      # @!attribute [r] paths
      #   @return [Paths]
      # @!attribute [r] reporter
      #   @return [Reporter]
      # @!attribute [r] tally
      #   @return [Tally]
      # @!attribute [r] dry_run
      #   @return [Boolean] report what would happen, touch nothing
      # @!attribute [r] force
      #   @return [Boolean] repoint symlinks that point somewhere else
      Context = Data.define(:paths, :reporter, :tally, :dry_run, :force) do
        # @return [String] ~/.agents with every symlink on the way resolved. On
        #   a machine set up the old way ~/.agents is itself a link to a
        #   checkout, so ../../.agents/skills/foo and
        #   ../../github/you/repo/skills/foo name the same directory, and only
        #   the physical path says so.
        def agents_real = File.realpath(paths.agents)
      end
    end
  end
end
