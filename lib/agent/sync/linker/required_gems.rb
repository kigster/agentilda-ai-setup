# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # Installs the gems every agent on the machine is told to use: openlanes,
      # the factory, and agent-lock, the `alock` that AGENTS.md makes mandatory.
      # Linking AGENTS.md without them hands every agent a rule it cannot follow.
      class RequiredGems
        # @return [Array<String>] what gets installed, in order
        NAMES = %w[openlanes agent-lock].freeze

        # @param context [Context]
        # @param runner [#system] runs the command; Kernel by default, a double
        #   in specs, so the suite never installs a gem
        def initialize(context, runner:)
          @context = context
          @runner = runner
        end

        # A failed install is reported and the run goes on: the links are worth
        # making whether or not a gem server answered.
        #
        # @return [void]
        def call
          return context.reporter.note("[dry-run] would install gems: #{NAMES.join(", ")}") if context.dry_run

          NAMES.each do |name|
            next if runner.system("gem", "install", name, "-N")

            context.reporter.warn("gem install #{name} failed, continuing")
          end
        end

        private

        # @return [Context]
        attr_reader :context
        # @return [#system]
        attr_reader :runner
      end
    end
  end
end
