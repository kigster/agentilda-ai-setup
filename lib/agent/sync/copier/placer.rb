# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Copier
      # Installs one copy-table row into ~/.agents and counts what it did. It
      # decides between four outcomes: nothing to copy, new
      # items only, a refusal, or a whole replacement.
      class Placer
        # @param agents [String] the ~/.agents directory
        # @param reporter [Reporter]
        # @param dry_run [Boolean]
        # @param force [Boolean]
        def initialize(agents:, reporter:, dry_run:, force:)
          @agents = agents
          @reporter = reporter
          @dry_run = dry_run
          @force = force
        end

        # @param entry [Entry, Bundle]
        # @return [Summary] what this one row added to the run
        # @raise [Error] when a file cannot be copied
        def call(entry)
          target = File.join(agents, entry.label)
          return absent(entry) unless entry.present?
          # A folder of skills, commands or bundles is a set of independent
          # items, so one that is already installed still takes what it lacks.
          return new_items(entry, target) if merge?(entry, target)
          return conflict(entry) if File.exist?(target) && !force

          replace(entry, target)
        end

        private

        # @return [String]
        attr_reader :agents

        # @return [Reporter]
        attr_reader :reporter

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :force

        # @param entry [Entry, Bundle]
        # @param target [String]
        # @return [Boolean] whether the row goes in item by item, into a real
        #   directory already there, rather than as a whole
        def merge?(entry, target)
          entry.directory? && File.directory?(target) && !File.symlink?(target) && !force
        end

        # Missing generated output means the build installs none, which is
        # worth a warning; anything else missing is merely not shipped.
        #
        # @param entry [Entry, Bundle]
        # @return [Summary]
        def absent(entry)
          if entry.generated?
            reporter.warn("#{entry.label} #{dim("not built: nothing configured installs one")}")
          else
            reporter.note("#{entry.label} #{dim("not in the gem's resources")}")
          end
          Summary.zero.with(skipped: 1)
        end

        # Copies each item the installed folder lacks. Only what is new is
        # named; the rest is one number.
        #
        # @param entry [Entry, Bundle]
        # @param target [String]
        # @return [Summary]
        def new_items(entry, target)
          fresh, there = entry.items.partition do |item|
            path = File.join(target, File.basename(item))
            !File.exist?(path) && !File.symlink?(path)
          end
          fresh.each { install_item(entry, item: it, target:) }
          report_items(entry.label, fresh.size, there.size)
          Summary.zero.with(copied: fresh.size, existing: there.size)
        end

        # @param entry [Entry, Bundle]
        # @param item [String]
        # @param target [String]
        # @return [void]
        def install_item(entry, item:, target:)
          name = File.basename(item)
          Tree.copy(item, File.join(target, name)) unless dry_run
          reporter.ok("#{entry.label}/#{name} #{dim("new")}")
        end

        # @param label [String]
        # @param fresh [Integer]
        # @param there [Integer]
        # @return [void]
        def report_items(label, fresh, there)
          detail = fresh.zero? ? "nothing new, #{there} already there" : "#{fresh} new, skipped #{there} already there"
          reporter.note("#{label} #{dim(detail)}")
        end

        # @param entry [Entry, Bundle]
        # @return [Summary]
        def conflict(entry)
          reporter.warn("#{entry.label} already there, pass --force to replace it")
          Summary.zero.with(conflicts: 1)
        end

        # @param entry [Entry, Bundle]
        # @param target [String]
        # @return [Summary]
        def replace(entry, target)
          unless dry_run
            FileUtils.rm_rf(target)
            entry.directory? ? copy_items(entry, target) : Tree.copy(entry.source, target)
          end
          reporter.ok("#{entry.label} #{dim("<- #{entry.origin}")}")
          Summary.zero.with(copied: 1)
        end

        # @param entry [Entry, Bundle]
        # @param target [String]
        # @return [void]
        def copy_items(entry, target)
          FileUtils.mkdir_p(target)
          entry.items.each { Tree.copy(it, File.join(target, File.basename(it))) }
        end

        # @param text [String]
        # @return [String]
        def dim(text) = reporter.paint(text, 2)
      end
    end
  end
end
