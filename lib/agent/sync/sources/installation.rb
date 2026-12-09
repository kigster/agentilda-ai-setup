# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Sources
      # One install run, start to finish: binaries, then the gem's own skills,
      # then every source, then the prune and the manifest. Built fresh per run
      # because what it has claimed so far is the run's state and no other's.
      class Installation
        # @param paths [Paths] already resolved through any symlinks
        # @param reporter [Reporter]
        # @param runner [Runner]
        # @param configuration [Configuration] already read and checked
        # @param dry_run [Boolean]
        # @param force [Boolean] wipe staging and reclaim paths this installer did not put there
        # @param executables [Boolean] false runs no installer of any kind
        def initialize(paths:, reporter:, runner:, configuration:, dry_run:, force:, executables:)
          @paths = paths
          @reporter = reporter
          @runner = runner
          @configuration = configuration
          @dry_run = dry_run
          @force = force
          @executables = executables
          @labels = Labels.new(work: paths.work, home: paths.home)
        end

        # @return [void]
        def call
          reporter.say(bold("Installing sources into #{paths.work}"))
          reporter.say(reporter.paint("dry run — nothing will be written", 33)) if dry_run
          tools
          reporter.say

          # Read before the wipe, because the manifest lives in staging. The
          # new record starts empty under --force, but forgetting what was
          # installed is not the same as unlinking it, and only the old record
          # knows which of today's leftovers this installer put there.
          previous = Manifest.load(manifest_file)
          wipe
          linker = Linker.new(manifest: force ? previous.fresh : Manifest.load(manifest_file),
                              reporter:, labels:, dry_run:, force:)
          reconciled = place_all(linker)

          Pruner.new(linker:, reporter:, labels:, plugins: paths.plugins, dry_run:).prune(previous.paths, reconciled)
          linker.manifest.save unless dry_run
          reporter.say
          reporter.say("#{bold("Done.")} `list` shows what is installed from where.")
        end

        private

        # @return [Paths]
        attr_reader :paths

        # @return [Reporter]
        attr_reader :reporter

        # @return [Runner]
        attr_reader :runner

        # @return [Configuration]
        attr_reader :configuration

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :force

        # @return [Boolean]
        attr_reader :executables

        # @return [Labels]
        attr_reader :labels

        # @return [String]
        def manifest_file = File.join(paths.staging, "manifest.json")

        # @param text [String]
        # @return [String]
        def bold(text) = reporter.paint(text, 1)

        # Binaries before skills. A source's `install:` may be one of them, and
        # `bt setup skills` cannot run on a machine that has no `bt`.
        #
        # @return [void]
        def tools
          if executables
            Toolbox.new(reporter:, runner:, dry_run:, force:).install_all(configuration)
          else
            reporter.say
            reporter.note("--no-executables: agents: and executables: left alone, command sources not run")
          end
        end

        # @return [void]
        def wipe
          return unless force

          if executables
            reporter.say(reporter.paint("--force: wiping .sources for a clean re-clone", 33))
            FileUtils.rm_rf(paths.staging) unless dry_run
          else
            # What a command or framework source's command wrote is the one
            # thing in staging this run cannot rebuild, so wiping it would leave
            # it to the next run to execute again.
            reporter.say(reporter.paint("--force: wiping .sources, keeping command sources' output (--no-executables)", 33))
            configuration.sources.reject(&:runs?).each { FileUtils.rm_rf(Checkout.new(source: it, staging: paths.staging).dir) } unless dry_run
          end
        end

        # @param linker [Linker]
        # @return [Array<String>] owners enumerated in full, and so safe to prune against
        def place_all(linker)
          FileUtils.mkdir_p([paths.skills, paths.plugins]) unless dry_run
          placement = Placement.new(linker:, reporter:, paths:, labels:, dry_run:)
          fetcher = Fetcher.new(reporter:, runner:, labels:, dry_run:, executables:)

          reporter.say(bold(Placement::OWN))
          own = placement.own_skills
          own + configuration.sources.filter_map do |source|
            reporter.say
            reporter.say(bold(source.name))
            reconcile(source, placement, fetcher)
          end
        end

        # @param source [Source]
        # @param placement [Placement]
        # @param fetcher [Fetcher]
        # @return [String, nil] its name when it was enumerated in full
        def reconcile(source, placement, fetcher)
          known = configuration.known_agents
          if known.any? && !source.for_any?(known)
            reporter.note(source.targeting_note)
            # Counted as reconciled, so whatever it installed last time is
            # pruned. Being for nobody here is a decision, and skills/
            # converges on what the configuration says. A source that simply
            # could not be fetched keeps its links instead, because a network
            # that was down is not an instruction to uninstall anything.
            return source.name
          end

          checkout = Checkout.new(source:, staging: paths.staging)
          placement.place(checkout) if fetcher.fetch(checkout)
        end
      end
    end
  end
end
