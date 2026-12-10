# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # What every command inherits: the ui helpers, the shared flags, and the
      # objects a command hands to the library (paths, reporter).
      class Command < Dry::CLI::Command
        include Dry::CLI::UI

        # @param subclass [Class]
        # @return [void]
        def self.inherited(subclass)
          super
          # A grandchild inherits its parent's options, -v included.
          return if subclass.options.any? { it.name == :verbose }

          subclass.option :verbose, type: :boolean, default: false, aliases: ["-v"],
                                    desc: "Print the full backtrace on failure"
        end

        private

        # @param env [Hash{String => String}]
        # @return [Paths] where this run reads and writes
        def paths(env: ENV) = Paths.default(env:)

        # @return [Reporter] progress lines on this command's error stream
        def reporter = Reporter.new(err:)
      end
    end
  end
end
