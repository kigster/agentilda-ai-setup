# frozen_string_literal: true

module Agent
  module Sync
    # The configuration file is missing, unreadable, or says something
    # agent-sync refuses to guess its way past.
    class ConfigError < Error
      # @return [Integer] EX_CONFIG
      def exit_code = 78
    end
  end
end
