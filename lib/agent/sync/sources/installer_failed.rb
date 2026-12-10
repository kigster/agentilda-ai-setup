# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # An `installer:` or `update:` line exited nonzero. Raised after every
      # selected entry has had its turn, so one broken vendor script does not
      # stop the rest, and a shell caller still sees the failure.
      class InstallerFailed < Error
      end
    end
  end
end
