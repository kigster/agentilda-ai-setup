# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Linker
      # Creates one symlink, refusing to destroy anything real.
      #
      # ~/.claude holds Claude Code's own state (settings.json, projects/,
      # history), and a setup step that overwrites any of it is a data-loss bug
      # wearing a helpful hat. So a real file or directory in the way is a
      # conflict, reported and skipped, unless the caller asked for a backup.
      class Link
        # @param context [Context]
        def initialize(context)
          @context = context
        end

        # @param source [String] the real path under ~/.agents
        # @param dest [String] where the link goes
        # @param label [String] how the report names it
        # @param backup [Boolean] move a real file at dest aside rather than
        #   report a conflict; only the two instruction links ask for this
        # @return [void]
        def call(source:, dest:, label:, backup: false)
          want = RelativeTarget.call(dest:, source:, home: context.paths.home)
          return relink(source, dest, label, want) if File.symlink?(dest)

          if File.exist?(dest)
            # A shared folder is never moved aside on a hunch: the alternative
            # is quietly renaming somebody's whole ~/.claude/skills directory.
            return conflict(:bad, "#{label} exists and is not a symlink, left untouched") unless backup

            Backup.new(context).call(dest, label)
          end

          write(dest, want)
          linked("#{label} -> #{want}")
        end

        private

        # @return [Context]
        attr_reader :context

        # dest is already a symlink: decide whether it is right, residue, or
        # someone else's decision.
        #
        # @return [void]
        def relink(source, dest, label, want)
          current = File.readlink(dest)
          if current == want || File.expand_path(current, File.dirname(dest)) == source
            context.tally.bump(:already)
            return context.reporter.note("#{label} already linked")
          end

          # A link that resolves to nothing is residue, not a decision, so
          # repointing it needs no force: there is nothing on the other end to
          # protect. A moved target leaves exactly this behind, and an agent
          # reading ~/AGENTS.md through it quietly reads no instructions at all.
          return repoint(dest, want, "#{label} repointed from #{current}, which resolved to nothing") unless File.exist?(dest)
          return repoint(dest, want, "#{label} repointed from #{current}") if context.force

          conflict(:warn, "#{label} points at #{current}, pass --force to repoint it")
        end

        # @return [void]
        def repoint(dest, want, message)
          FileUtils.rm_f(dest) unless context.dry_run
          write(dest, want)
          linked(message)
        end

        # @return [void]
        def write(dest, want)
          return if context.dry_run

          FileUtils.mkdir_p(File.dirname(dest))
          File.symlink(want, dest)
        end

        # @return [void]
        def linked(message)
          context.tally.bump(:linked)
          context.reporter.ok(message)
        end

        # @param level [Symbol] :warn or :bad, the reporter method
        # @return [void]
        def conflict(level, message)
          context.tally.bump(:conflicts)
          context.reporter.public_send(level, message)
        end
      end
    end
  end
end
