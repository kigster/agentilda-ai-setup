# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Linker
      # Removes a symlink whose target is gone, if and only if it aimed into
      # ~/.agents. That is what a source that stops installing a skill leaves
      # behind. Removing it breaks no rule: a dangling link into ~/.agents is
      # residue, not anything real.
      class Pruner
        # @param context [Context]
        def initialize(context)
          @context = context
        end

        # @param stale [String] the suspect link
        # @param label [String] how the report names it
        # @return [void]
        def call(stale, label)
          return unless File.symlink?(stale) && !File.exist?(stale)

          target = File.readlink(stale)
          return foreign(label, target) unless inside_agents?(stale, target)

          FileUtils.rm_f(stale) unless context.dry_run
          context.tally.bump(:pruned)
          context.reporter.ok("#{label} removed, #{target} is gone from #{context.paths.agents}")
        end

        private

        # @return [Context]
        attr_reader :context

        # The target's parent is resolved rather than the target itself, since
        # the target is exactly what no longer exists, so a link left over from
        # skills/foo still proves it pointed at ~/.agents/skills.
        #
        # @return [Boolean]
        def inside_agents?(stale, target)
          parent = File.realpath(File.dirname(File.expand_path(target, File.dirname(stale))))
          root = context.agents_real
          parent == root || parent.start_with?("#{root}/")
        rescue SystemCallError
          false
        end

        # @return [void]
        def foreign(label, target)
          context.tally.bump(:conflicts)
          context.reporter.warn("#{label} is broken but points outside #{context.paths.agents} (#{target}), left alone")
        end
      end
    end
  end
end
