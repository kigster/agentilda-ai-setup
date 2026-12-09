# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # Prints the version.
      class Version < Command
        desc "Print the version"

        # @return [void]
        def call(**)
          out.puts(Agent::Sync::VERSION)
        end
      end
    end
  end
end
