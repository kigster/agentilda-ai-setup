# frozen_string_literal: true

require "date"
require "fileutils"

module Agent
  module Sync
    class Linker
      # Moves a real file out of the way, dated, and never on top of a backup
      # that is already there: run twice in one day and the second run must not
      # destroy what the first one saved. That is the whole reason this exists,
      # so it is the part that may not be approximate.
      #
      # ISO order, so the backups of one file sort by date.
      class Backup
        # @param context [Context]
        # @param today [Date] injectable so the name is predictable in specs
        def initialize(context, today: Date.today)
          @context = context
          @today = today
        end

        # @param target [String] the real file to move aside
        # @param label [String] how the report names it
        # @return [String] the path it was (or under dry run would be) saved as
        def call(target, label)
          saved = free_name(target)
          FileUtils.mv(target, saved) unless context.dry_run
          context.reporter.warn("#{label} was a real file, saved as #{File.basename(saved)}")
          saved
        end

        private

        # @return [Context]
        attr_reader :context
        # @return [Date]
        attr_reader :today

        # @param target [String]
        # @return [String] target.backup.on.YYYY-MM-DD, or -2, -3 ... after it
        def free_name(target)
          base = "#{target}.backup.on.#{today.iso8601}"
          Enumerator.produce(1) { it + 1 }.lazy
                    .map { it == 1 ? base : "#{base}-#{it}" }
                    .find { !File.exist?(it) && !File.symlink?(it) }
        end
      end
    end
  end
end
