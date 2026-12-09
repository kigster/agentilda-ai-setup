# frozen_string_literal: true

module Agent
  module Sync
    # The user interrupted an interactive step.
    class Interrupted < Error
      # @return [Integer] 128 + SIGINT
      def exit_code = 130
    end
  end
end
