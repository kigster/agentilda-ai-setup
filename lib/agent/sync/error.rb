# frozen_string_literal: true

module Agent
  module Sync
    # Base of every error agent-sync raises on purpose. The Launcher prints the
    # message and exits with the error's code, without a backtrace.
    class Error < StandardError
      # @return [Integer] the process exit status this error maps to
      def exit_code = 1
    end
  end
end
