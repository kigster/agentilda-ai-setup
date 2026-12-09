# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # Brings an installed environment up to date: pulls every source, copies
      # the skills and plugins that changed over the ones in ~/.agents, and
      # relinks. Runs no installer, so nothing new lands on PATH.
      class Refresh < Command
        desc "Pull every source, update skills and plugins in ~/.agents, and relink; runs no installers"

        option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"

        # @param dry_run [Boolean]
        # @return [void]
        def call(dry_run:, **)
          return if Sources.new(paths:, reporter:).refresh(dry_run:) == :seeded

          # A pulled skill differs from the copy already in ~/.agents, and the
          # copy step leaves existing items alone unless forced.
          Copier.new(paths:, reporter:, dry_run:, force: true, only: %i[skills plugins]).call
          Linker.new(paths:, reporter:, dry_run:, runner: nil).call
        end
      end
    end
  end
end
