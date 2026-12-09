# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Sources
      # Gets a source's contents into the staging directory: a clone or a
      # `git pull` for a repository, one run of its command for a command or
      # framework source.
      class Fetcher
        # @param reporter [Reporter]
        # @param runner [Runner]
        # @param labels [Labels]
        # @param dry_run [Boolean]
        # @param executables [Boolean] false under --no-executables: install what an
        #   earlier run left behind, but run nothing to produce more
        def initialize(reporter:, runner:, labels:, dry_run:, executables:)
          @reporter = reporter
          @runner = runner
          @labels = labels
          @dry_run = dry_run
          @executables = executables
        end

        # @param checkout [Checkout]
        # @return [Boolean] whether this source is ready to install from
        def fetch(checkout) = checkout.source.runs? ? run_command(checkout) : current_clone?(checkout)

        private

        # @return [Reporter]
        attr_reader :reporter

        # @return [Runner]
        attr_reader :runner

        # @return [Labels]
        attr_reader :labels

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :executables

        # @param checkout [Checkout]
        # @return [Boolean] whether the clone is present and current
        def current_clone?(checkout)
          name = checkout.source.name
          if checkout.repo?
            reporter.note("#{name}: updating #{labels.short(checkout.dir)}")
            return true if dry_run

            git_succeeds?("-C", checkout.dir, "pull", "--ff-only", "--quiet", name:, verb: "pull")
          else
            reporter.note("#{name}: cloning #{checkout.source.repo}")
            return true if dry_run

            FileUtils.mkdir_p(File.dirname(checkout.dir))
            git_succeeds?("clone", "--quiet", checkout.source.repo, checkout.dir, name:, verb: "clone")
          end
        end

        # @param args [Array<String>] argv after `git`
        # @param name [String] source name, for the failure message
        # @param verb [String] "pull" or "clone", for the failure message
        # @return [Boolean]
        def git_succeeds?(*, name:, verb:)
          _out, err, status = runner.capture("git", *)
          reporter.bad("#{name}: git #{verb} failed — #{err.lines.first&.strip}") unless status.success?
          status.success?
        end

        # A command or framework source is fetched by running its command
        # rather than by cloning.
        #
        # It runs once. `npx` re-downloads its package on every invocation and
        # an install is something people run several times a day, so a source
        # whose output is already sitting in staging is left alone. `-f` wipes
        # staging before any of this happens, which is what makes it the way
        # to run the command again.
        #
        # The command runs with its working directory inside staging, which is
        # the whole reason this stays inside the model the rest of the
        # installer is built on. `npx skills add … -g` would write into
        # `~/.claude/skills` instead, where there is no manifest entry to
        # record it, no filter to narrow it and no prune to take it back.
        #
        # @param checkout [Checkout]
        # @return [Boolean] whether the output is there to install from
        def run_command(checkout)
          source = checkout.source
          if checkout.ran?
            reporter.note("#{source.name}: already installed — `-f` runs it again")
            return true
          end

          unless executables
            # False, so the source is not counted as reconciled and keeps
            # whatever links it has: not running a command is not an
            # instruction to uninstall.
            reporter.note("#{source.name}: --no-executables, not running: #{source.install}")
            return false
          end

          reporter.note("#{source.name}: $ #{source.install}")
          return true if dry_run

          execute(checkout)
        end

        # A blank `install:` never gets this far: the configuration refuses it.
        #
        # @param checkout [Checkout]
        # @return [Boolean] whether the command exited 0
        def execute(checkout)
          source = checkout.source
          argv = source.argv
          contain(checkout.dir)
          stdout, stderr, status = runner.capture(*argv, chdir: checkout.dir)
          return true if status.success?

          reporter.bad("#{source.name}: #{argv.first} exited #{status.exitstatus}#{said(stderr, stdout)}")
          forget(checkout)
          false
        rescue Errno::ENOENT
          reporter.bad("#{source.name}: #{argv.first} is not on PATH")
          forget(checkout)
          false
        end

        # A framework's directory existing is what says it has run (see
        # {Checkout#ran?}), so a failed run takes the directory away again, or
        # the next install would report it installed and never retry. Nothing
        # is lost: the directory did not exist before this run made it, since
        # a framework whose directory exists is not run at all.
        #
        # A command source needs none of this: it counts as run only once it
        # has written something to adopt.
        #
        # @param checkout [Checkout]
        # @return [void]
        def forget(checkout)
          FileUtils.rm_rf(checkout.dir) if checkout.source.framework?
        end

        # An installer with a --local flag finds "the current repo" by walking
        # up for a .git, and from inside staging the first one it meets may be
        # whatever repository the work directory sits in. Making the staging
        # directory a repository of its own stops the walk where the
        # containment does.
        #
        # @param dir [String]
        # @return [void]
        def contain(dir)
          FileUtils.mkdir_p(dir)
          runner.capture("git", "init", "-q", dir) unless File.directory?(File.join(dir, ".git"))
        end

        # The last thing a failed command said, whichever stream it said it on.
        # A command that fails is usually explaining itself on one of the two,
        # and reporting only that it exited 1 wastes the explanation.
        #
        # @param streams [Array<String>]
        # @return [String] ready to append to a message, or empty
        def said(*streams)
          line = streams.filter_map { it.to_s.lines.map(&:strip).reject(&:empty?).last }.first
          line ? " — #{line}" : ""
        end
      end
    end
  end
end
