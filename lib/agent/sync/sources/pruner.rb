# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Sources
      # Takes back the links a run no longer makes.
      #
      # A filter that only ever adds is not a filter: tighten `exclude_skills`
      # and the skill you just excluded would sit in skills/ forever, still
      # linked, still loaded, with nothing left to say why. The same goes for a
      # skill an upstream repository has since deleted or renamed.
      #
      # Only owners this run actually enumerated are pruned, and only paths the
      # previous manifest claimed, so a source whose clone failed on a network
      # blip keeps its skills instead of losing them.
      class Pruner
        # @param linker [Linker] what this run installed, and the manifest it writes
        # @param reporter [Reporter]
        # @param labels [Labels]
        # @param plugins [String] the plugins/ directory
        # @param dry_run [Boolean]
        def initialize(linker:, reporter:, labels:, plugins:, dry_run:)
          @linker = linker
          @reporter = reporter
          @labels = labels
          @plugins = plugins
          @dry_run = dry_run
        end

        # @param previous [Hash{String => String}] dest => owner, as of the last run
        # @param reconciled [Array<String>] owners this run enumerated in full
        # @return [void]
        def prune(previous, reconciled)
          stale = previous.select do |dest, owner|
            reconciled.include?(owner) && !linker.installed?(dest) && !linker.installed?(canonical(dest))
          end
          return if stale.empty?

          reporter.say
          reporter.say(reporter.paint("no longer installed", 1))
          stale.each { |dest, owner| drop(dest, owner) }
        end

        private

        # @return [Linker]
        attr_reader :linker

        # @return [Reporter]
        attr_reader :reporter

        # @return [Labels]
        attr_reader :labels

        # @return [String]
        attr_reader :plugins

        # @return [Boolean]
        attr_reader :dry_run

        # @param dest [String]
        # @param owner [String]
        # @return [void]
        def drop(dest, owner)
          short = labels.short(dest)
          if File.symlink?(dest)
            reporter.note("#{short}: dropped by #{owner}")
            FileUtils.rm_f(dest) unless dry_run
          elsif File.directory?(dest) && File.dirname(dest) == plugins
            # A bundle is a copy rather than a link, and plugins/ is
            # regenerable in full from the configuration, so a copy this
            # installer made and no longer makes is removed rather than left to
            # sit there unexplained.
            reporter.note("#{short}: dropped by #{owner}")
            FileUtils.rm_rf(dest) unless dry_run
          elsif File.exist?(dest)
            reporter.warn("#{short} is no longer installed by #{owner} but is not a symlink — left alone")
          end
          linker.manifest.forget(dest) unless dry_run
        end

        # The same link under the same name, spelled the way this run spells
        # it. A manifest written through another spelling of the work directory
        # (it is often reached through a symlink) holds the other spelling, and
        # unlinking one of those would take the link this run had just made.
        #
        # @param path [String]
        # @return [String]
        def canonical(path)
          File.join(File.realpath(File.dirname(path)), File.basename(path))
        rescue Errno::ENOENT
          path
        end
      end
    end
  end
end
