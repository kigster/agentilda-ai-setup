# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # `agent-sync agents [list|install|update] [NAME...]`, over the
      # configuration's `agents:` block.
      class Agents < Tools
        desc "List, install or update the coding agents the configuration lists"

        example ["", "install", "install claude codex", "install claude codex --reinstall", "update", "update -n"]

        private

        # @return [String]
        def kind = "agents"
      end
    end
  end
end
