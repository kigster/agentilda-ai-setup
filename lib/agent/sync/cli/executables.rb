# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # `agent-sync executables [list|install|update] [NAME...]`, over the
      # configuration's `executables:` block.
      class Executables < Tools
        desc "List, install or update the executables the configuration lists"

        example ["", "install", "install bt", "install bt --reinstall", "update", "update -n"]

        private

        # @return [String]
        def kind = "executables"
      end
    end
  end
end
