# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    # Pulls external skills and plugins into the work directory, and installs
    # the coding agents and executables a machine should have.
    #
    # Reads the first configuration of {Paths#config_candidates} that exists;
    # with none, a first run seeds the work directory's `configuration.yml`
    # from the gem's `configuration.example.yml`. Each source is cloned into
    # `.sources/<name>` (kept only so the next run can `git pull` instead of
    # re-cloning) and installed into `skills/` or `plugins/`, all three under
    # the work directory and all regenerable from the configuration plus the
    # gem's own `resources/skills`, which is always linked in too.
    #
    # A `type: command` source has no repository. It runs its `install:`
    # command inside `.sources/<name>` and then installs what turned up there,
    # which keeps a command installer inside the same manifest, filter and
    # prune that everything else relies on. A `type: framework` source runs the
    # same way but installs more than skills or plugins, wherever it likes, so
    # nothing is adopted from it and nothing is pruned.
    #
    # @example
    #   sources = Agent::Sync::Sources.new(paths: Agent::Sync::Paths.default, reporter: Agent::Sync::Reporter.new)
    #   sources.install(dry_run: true)
    #   puts sources.list
    class Sources
      # @param paths [Paths] where everything is read from and written to
      # @param reporter [Reporter] progress lines
      # @param runner [Runner] every process started on the way
      # @param input [IO] where a first run's yes or no comes from
      # @param env [Hash{String => String}] read for EDITOR and VISUAL
      def initialize(paths:, reporter:, runner: Runner.new, input: $stdin, env: ENV)
        @paths = paths
        @reporter = reporter
        @runner = runner
        @file = ConfigurationFile.new(paths:, reporter:, runner:, input:, env:)
      end

      # Installs the agents and executables that are missing, then clones or
      # updates every source and links what it carries.
      #
      # @param dry_run [Boolean] say what would happen, write nothing
      # @param force [Boolean] wipe staging, re-clone, reclaim, reinstall tools already present
      # @param executables [Boolean] false runs no installer: no agents, executables or commands
      # @return [Symbol] :installed, or :seeded when a first run stopped after seeding a configuration
      # @raise [ConfigError] when the configuration says something the installer will not guess past
      def install(dry_run: false, force: false, executables: true)
        return :seeded unless file.ready?

        configuration = file.load
        FileUtils.mkdir_p(paths.work) unless dry_run
        Installation.new(paths: resolved, reporter:, runner:, configuration:, dry_run:, force:, executables:).call
        :installed
      end

      # `git pull` every source and relink, running no agent, executable or
      # command installer.
      #
      # @param dry_run [Boolean]
      # @return [Symbol] :installed or :seeded, as {#install}
      # @raise [ConfigError]
      def refresh(dry_run: false) = install(dry_run:, executables: false)

      # Reads only: unlike {#install}, it never seeds a missing configuration.
      #
      # @return [String] what is configured and what is installed
      # @raise [ConfigError] when there is no configuration, or it is invalid
      def list
        existing!("to list")

        work = resolved
        Listing.new(reporter:, runner:, staging: work.staging)
               .render(file.load.sources, Manifest.load(File.join(work.staging, "manifest.json")), config_label: file.label)
      end

      # Everything `install` would refuse, refused without touching the disk.
      # `config` runs this after every edit, and seeding here would turn a
      # missing file into a valid one.
      #
      # @return [Configuration] the configuration, read and found valid
      # @raise [ConfigError] when there is no configuration, or it is invalid
      def check
        existing!("to check")
        file.load.tap { reporter.ok("#{file.label} is valid") }
      end

      # The `agents` and `executables` verbs: the same reconciliation a bare
      # install does, narrowed to the names asked for, and reporting only
      # unless the verb says otherwise. Never seeds a missing configuration:
      # a report or a dry run must leave the disk as it found it.
      #
      # @param kind [String] "agents" or "executables"
      # @param verb [String, nil] nil reports, "install" installs what is missing, "update" runs `update:` lines
      # @param names [Array<String>] narrow the block to these; empty means all of it
      # @param dry_run [Boolean]
      # @param force [Boolean] run the installer even for one already here
      # @param executables [Boolean] false refuses any verb, since every verb runs an installer
      # @return [void]
      # @raise [UsageError] for a kind or verb nothing implements
      # @raise [ConfigError] for a name the block does not list, a verb --no-executables forbids,
      #   or no configuration at all
      # @raise [InstallerFailed] when any selected installer or update exited nonzero
      def tools(kind, verb = nil, names = [], dry_run: false, force: false, executables: true)
        raise UsageError, "unknown block #{kind.inspect}, expected #{Vocabulary::TOOL_KINDS.join(" or ")}" unless Vocabulary::TOOL_KINDS.include?(kind)
        raise UsageError, "unknown verb #{verb.inspect}, expected #{Vocabulary::TOOL_VERBS.join(" or ")}" unless verb.nil? || Vocabulary::TOOL_VERBS.include?(verb)
        # Refused before the block is even read, so whether it is empty cannot
        # change the answer.
        raise ConfigError, "#{file.label}: `#{kind} #{verb}` runs installers, which --no-executables forbids" if verb && !executables

        existing!
        selected = narrow(kind, file.load.tools(kind), names)
        return if selected.nil?

        toolbox = Toolbox.new(reporter:, runner:, dry_run:, force:)
        verb == "update" ? toolbox.update(kind, selected) : toolbox.reconcile(kind, selected, installing: verb == "install")
        raise InstallerFailed, "#{kind}: #{toolbox.failures.join(", ")} failed" if toolbox.failures.any?
      end

      private

      # @return [Paths]
      attr_reader :paths

      # @return [Reporter]
      attr_reader :reporter

      # @return [Runner]
      attr_reader :runner

      # @return [ConfigurationFile]
      attr_reader :file

      # Only `install` and `refresh` seed a first configuration; everything
      # else refuses, naming the files it looked for.
      #
      # @param purpose [String, nil] appended to "no configuration"
      # @return [void]
      # @raise [ConfigError] when no candidate file exists
      def existing!(purpose = nil)
        return file.ready? if file.path

        looked = paths.config_candidates.map { file.label(it) }.join(", ")
        raise ConfigError, "no configuration#{" #{purpose}" if purpose} (#{looked}); run `agent-sync config install` first"
      end

      # The manifest records absolute paths, and the work directory is often
      # reachable by more than one of them (a symlinked home, macOS's /var).
      # Two runs that disagreed about the spelling would each read the other's
      # links as stale, so every run spells it the way the filesystem does.
      #
      # @return [Paths]
      def resolved = paths.with(work: real(paths.work), resources: real(paths.resources))

      # @param dir [String]
      # @return [String]
      def real(dir) = File.exist?(dir) ? File.realpath(dir) : dir

      # @param kind [String]
      # @param tools [Array<Tool>]
      # @param names [Array<String>]
      # @return [Array<Tool>, nil] nil when the block is empty, which is said
      # @raise [ConfigError] for a name the block does not list
      def narrow(kind, tools, names)
        if tools.empty?
          reporter.say
          reporter.note("no #{kind}: block in #{file.label}")
          return nil
        end
        return tools if names.empty?

        unknown = names - tools.map(&:name)
        raise ConfigError, "#{file.label}: not listed under #{kind}: #{unknown.join(", ")}" unless unknown.empty?

        tools.select { names.include?(it.name) }
      end
    end
  end
end
