# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # ~/.agents, or the AGENTS.md inside it, is not there to link from. The
      # copy step puts both in place, so this means it has not run, or failed.
      class MissingSourceError < Error
        # @return [Integer] EX_NOINPUT
        def exit_code = 66
      end
    end
  end
end
