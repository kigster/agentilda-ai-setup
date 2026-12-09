# frozen_string_literal: true

module Agent
  module Sync
    # Links ~/.agents into ~/.claude: the second half of `install`, after the
    # copy has put ~/.agents in place.
    #
    #   ~/AGENTS.md          -> .agents/config/AGENTS.md
    #   ~/.claude/CLAUDE.md  -> ../.agents/config/AGENTS.md
    #   ~/.claude/<dir>      -> ../.agents/<dir>          for each top-level folder
    #
    # It is a reconciler, not an installer: anything already correct is
    # reported and left alone, so the safe answer to "did I ever link that?" is
    # to run it again. It never replaces a real file or directory, and every
    # link it writes is relative, so the tree survives a different $HOME.
    #
    # @example
    #   summary = Agent::Sync::Linker.new(paths:, reporter:).call
    #   summary.linked #=> 3
    class Linker
      # Folders in ~/.agents that are not linked into ~/.claude. config holds
      # AGENTS.md, which is linked by name as CLAUDE.md; linking the folder too
      # would put the same instructions in front of Claude twice.
      SKIP_DIRS = %w[config].freeze

      # Folders that exist as real directories in ~/.claude and take one link
      # per child rather than one for the whole folder. skills/ added after the
      # first link were invisible to Claude until this descended into them.
      #
      # plugins belongs here because ~/.claude/plugins is Claude's own, holding
      # installed_plugins.json, marketplaces/ and cache/. Linking the folder
      # whole would clobber that, or be skipped as a real directory and link
      # nothing; one link per bundle puts ours beside Claude's files.
      DESCEND_DIRS = %w[skills commands agents plugins].freeze

      # @param paths [Paths] reads agents, claude and home
      # @param reporter [Reporter] where every line goes
      # @param dry_run [Boolean] report what would happen, write nothing
      # @param force [Boolean] also repoint symlinks aimed somewhere else; never
      #   touches a real file or directory
      # @param runner [#system, nil] runs `gem install`; nil skips the gems, as refresh and specs do
      def initialize(paths:, reporter:, dry_run: false, force: false, runner: Kernel)
        @paths = paths
        @reporter = reporter
        @dry_run = dry_run
        @force = force
        @runner = runner
      end

      # Each call counts from zero, so one Linker can be run twice and report
      # the second run on its own.
      #
      # @return [Summary] what the run did, counted per outcome
      # @raise [MissingSourceError] when ~/.agents is missing on a real run, or
      #   has no config/AGENTS.md
      def call
        context = Context.new(paths:, reporter:, tally: Tally.new, dry_run:, force:)
        Run.new(context, runner:).call
      end

      private

      # @return [Paths]
      attr_reader :paths
      # @return [Reporter]
      attr_reader :reporter
      # @return [Boolean]
      attr_reader :dry_run
      # @return [Boolean]
      attr_reader :force
      # @return [#system]
      attr_reader :runner
    end
  end
end
