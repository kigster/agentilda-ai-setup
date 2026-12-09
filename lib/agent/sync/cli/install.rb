# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # Builds this machine's agentic environment in three steps: assemble
      # skills and plugins from the configuration, copy them into ~/.agents
      # with every link resolved, then link ~/.agents into ~/.claude.
      class Install < Command
        desc "Install everything the configuration lists into ~/.agents, then link it into ~/.claude"

        option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"
        option :overwrite, type: :boolean, default: false,
                           desc: "Replace what is already in ~/.agents and repoint links that aim elsewhere"
        option :refetch, type: :boolean, default: false, desc: "Wipe the cloned sources and clone every one again"
        option :sources, type: :boolean, default: true, desc: "Assemble skills and plugins first (--no-sources copies what is there)"
        option :setup, type: :boolean, default: true, desc: "Link ~/.agents into ~/.claude afterwards"
        option :gems, type: :boolean, default: true, desc: "Install the openlanes and agent-lock gems while linking"
        option :executables, type: :boolean, default: true,
                             desc: "Run agent, executable and command installers (claude, npx, curl)"
        option :skills, type: :boolean, default: false, desc: "Copy only skills (combinable)"
        option :plugins, type: :boolean, default: false, desc: "Copy only plugins (combinable)"
        option :commands, type: :boolean, default: false, desc: "Copy only commands (combinable)"

        example ["", "--dry-run", "--skills --no-executables", "--overwrite"]

        # @param options [Hash{Symbol => Boolean}] the flags above
        # @return [void]
        def call(**options)
          only = %i[skills plugins commands].select { options[it] }
          dry_run = options[:dry_run]
          if assemble?(options, only) &&
             assemble(dry_run:, refetch: options[:refetch], executables: options[:executables]) == :seeded
            return
          end

          Copier.new(paths:, reporter:, dry_run:, force: options[:overwrite], only:).call
          link(dry_run:, overwrite: options[:overwrite], gems: options[:gems]) if options[:setup]
          Copier::PathHint.new(paths:, reporter:).call
        end

        private

        # Selecting only commands needs no build, since commands come from the
        # gem itself rather than from any source.
        #
        # @param options [Hash{Symbol => Boolean}]
        # @param only [Array<Symbol>]
        # @return [Boolean]
        def assemble?(options, only) = options[:sources] && (only.empty? || only.intersect?(%i[skills plugins]))

        # @param dry_run [Boolean]
        # @param overwrite [Boolean] repoint links that aim somewhere else
        # @param gems [Boolean] install the gems agents rely on
        # @return [void]
        def link(dry_run:, overwrite:, gems:)
          Linker.new(paths:, reporter:, dry_run:, force: overwrite, runner: (Kernel if gems)).call
        end

        # @param dry_run [Boolean]
        # @param refetch [Boolean]
        # @param executables [Boolean]
        # @return [Symbol] :installed, or :seeded when a first run only wrote a configuration to edit
        def assemble(dry_run:, refetch:, executables:)
          reporter.say(reporter.paint("Assembling skills and plugins", 1))
          Sources.new(paths:, reporter:).install(dry_run:, force: refetch, executables:)
        end
      end
    end
  end
end
