# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # The `agents:` and `executables:` blocks: reported, installed when
      # missing, updated when asked for by name.
      class Toolbox
        # @param reporter [Reporter]
        # @param runner [Runner]
        # @param dry_run [Boolean]
        # @param force [Boolean] run the installer even for one already here
        def initialize(reporter:, runner:, dry_run:, force:)
          @reporter = reporter
          @runner = runner
          @dry_run = dry_run
          @force = force
          @failures = []
        end

        # @return [Array<String>] the entries whose installer or update exited nonzero, in order
        attr_reader :failures

        # What a bare install does before it looks at a single source: bring
        # the binaries up first, agents then executables, because a source's
        # `install:` may well be one of them. A tool that reports itself
        # present is skipped, so the usual run does nothing here.
        #
        # @param configuration [Configuration]
        # @return [void]
        def install_all(configuration)
          Vocabulary::TOOL_KINDS.each do |kind|
            tools = configuration.tools(kind)
            reconcile(kind, tools, installing: true) unless tools.empty?
          end
        end

        # One block, reported and optionally installed.
        #
        # @param kind [String] "agents" or "executables"
        # @param tools [Array<Tool>] already narrowed to what was asked for
        # @param installing [Boolean] whether a missing one should actually be installed
        # @return [void]
        def reconcile(kind, tools, installing:)
          heading(kind)
          tools.each { reconcile_one(kind, it, installing:) }
        end

        # `<block> update [name...]`: run each entry's `update:` line, for the
        # entries that have one and are already here.
        #
        # Nothing else reaches this. A bare run installs what is missing and
        # leaves what is present alone, because a sync that reinstalled a
        # vendor's CLI every time would be a different tool than this one.
        #
        # @param kind [String] "agents" or "executables"
        # @param tools [Array<Tool>] already narrowed to what was asked for
        # @return [void]
        def update(kind, tools)
          heading(kind)
          tools.each { update_one(kind, it) }
        end

        private

        # @return [Reporter]
        attr_reader :reporter

        # @return [Runner]
        attr_reader :runner

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :force

        # @param kind [String]
        # @return [void]
        def heading(kind)
          reporter.say
          reporter.say(reporter.paint(kind, 1))
        end

        # @param kind [String]
        # @param tool [Tool]
        # @param installing [Boolean]
        # @return [void]
        def reconcile_one(kind, tool, installing:)
          here = tool.installed?(runner)
          return reporter.ok("#{tool.name} #{reporter.paint(tool.evidence(runner), 2)}") if here && !force

          state = here ? "already installed" : "not installed"
          return reporter.note("#{tool.name} #{state}, and no installer: to run") unless tool.installer
          return reporter.note("#{tool.name} #{state} — `agent-sync #{kind} install #{tool.name}` runs: #{tool.installer}") unless installing
          return reporter.note("#{tool.name} would run: #{tool.installer}") if dry_run

          again = force && here ? reporter.paint(" (reinstalling)", 33) : ""
          reporter.say("  #{reporter.paint("·", 2)} #{tool.name}#{again}: #{tool.installer}")
          status = runner.shell(tool.installer)
          return reporter.ok("#{tool.name} installed") if status.success?

          failures << tool.name
          reporter.bad("#{tool.name}: installer exited #{status.exitstatus}")
        end

        # @param kind [String]
        # @param tool [Tool]
        # @return [void]
        def update_one(kind, tool)
          return reporter.note("#{tool.name}: no update: to run") unless tool.update
          # Updating something that is not here is installing it, which is the
          # other verb's job and says so.
          return reporter.note("#{tool.name} not installed — `agent-sync #{kind} install #{tool.name}` first") unless tool.installed?(runner)
          return reporter.note("#{tool.name} would run: #{tool.update}") if dry_run

          reporter.say("  #{reporter.paint("·", 2)} #{tool.name}: #{tool.update}")
          status = runner.shell(tool.update)
          return reporter.ok("#{tool.name} updated") if status.success?

          failures << tool.name
          reporter.bad("#{tool.name}: update exited #{status.exitstatus}")
        end
      end
    end
  end
end
