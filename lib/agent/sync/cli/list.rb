# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # Shows every configured source: its type, where it comes from, how it
      # is narrowed, and what it installed. Reads only; runs nothing.
      class List < Command
        desc "Show every source in the configuration and what it installed"

        # @return [void]
        def call(**)
          text = Sources.new(paths:, reporter:).list
          out.puts(text) if text
        end
      end
    end
  end
end
