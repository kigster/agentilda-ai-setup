# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    # Copies the gem's resources and the assembled skills and plugins into
    # ~/.agents, with every symlink resolved, so ~/.agents holds real files and
    # the gem or the work dir can be moved or deleted without anything dangling.
    #
    # This is the middle of three steps: the sources build makes skills/ and
    # plugins/ in the work dir before it, and the linking step points ~/.claude
    # at ~/.agents after it. The trade it makes on purpose: editing a skill no
    # longer shows up in ~/.claude until this runs again, because an installed
    # tree that keeps working when its source moves is worth a copy step.
    #
    # A folder already in ~/.agents is compared item by item: a skill, command
    # or bundle not there yet is copied in, one that is there is left alone and
    # only counted. So a new skill arrives without --force, and an edited one
    # still needs it.
    #
    # @example
    #   Agent::Sync::Copier.new(paths: Agent::Sync::Paths.default, reporter: Agent::Sync::Reporter.new).call
    class Copier
      # The labels a run can be narrowed to.
      SELECTABLE = %i[skills plugins commands].freeze

      # @param paths [Paths]
      # @param reporter [Reporter]
      # @param dry_run [Boolean] say what would be copied, write nothing
      # @param force [Boolean] replace what is already installed
      # @param only [Array<Symbol>] a subset of {SELECTABLE}; empty means everything
      # @raise [UsageError] when only names something that cannot be selected
      def initialize(paths:, reporter:, dry_run: false, force: false, only: [])
        unknown = only.map(&:to_sym) - SELECTABLE
        raise UsageError, "cannot copy only #{unknown.join(", ")}" if unknown.any?

        @paths = paths
        @reporter = reporter
        @dry_run = dry_run
        @force = force
        @only = only.map(&:to_sym)
        @preflight = Preflight.new(paths:, reporter:, dry_run:, force:, selected: method(:selected?))
        @placer = Placer.new(agents: paths.agents, reporter:, dry_run:, force:)
      end

      # @return [Summary] what was copied, left alone, skipped and refused
      # @raise [NotBuilt] when the sources build produced no skills
      # @raise [LinkedHome] when ~/.agents is a symlink and force is off
      # @raise [Error] when a file cannot be copied
      def call
        preflight.require_built!
        header
        preflight.release_link!
        FileUtils.mkdir_p(paths.agents) unless dry_run
        summary = Table.for(paths).select { selected?(it.label) }.sum(Summary.zero) { placer.call(it) }
        footer(summary)
        summary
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

      # @return [Array<Symbol>]
      attr_reader :only

      # @return [Preflight] the checks that can stop the run before it copies
      attr_reader :preflight

      # @return [Placer] what installs one row
      attr_reader :placer

      # @param label [String] a copy-table label
      # @return [Boolean] whether it is part of this run
      def selected?(label) = only.empty? || only.include?(label.to_sym)

      # @return [void]
      def header
        reporter.say
        reporter.say(reporter.paint("Copying #{paths.resources} and #{paths.work} into #{paths.agents}", 1))
        reporter.say(reporter.paint("dry run: nothing will be written", 33)) if dry_run
        reporter.say
      end

      # @param summary [Summary]
      # @return [void]
      def footer(summary)
        reporter.say
        reporter.say("  #{reporter.paint(summary.to_s, 1)}")
        return unless summary.kept_anything? && !force

        reporter.say
        reporter.say("  #{reporter.paint("Nothing already installed was replaced. Re-run with --force to update.", 33)}")
      end
    end
  end
end
