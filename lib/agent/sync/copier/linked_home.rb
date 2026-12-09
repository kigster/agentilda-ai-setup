# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # ~/.agents is a symlink, the old arrangement where it was the checkout
      # itself. Replacing it with a directory is what breaks a machine set up
      # that way, so it is never done without --force.
      class LinkedHome < Error
        # @return [Integer] EX_DATAERR
        def exit_code = 65
      end
    end
  end
end
