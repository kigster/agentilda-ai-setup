# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # A required directory the sources build should have made is not there.
      # An installed tree with no skills in it is not a smaller installation,
      # it is a broken one, so the copy stops rather than reporting success.
      class NotBuilt < Error
        # @return [Integer] EX_SOFTWARE
        def exit_code = 70
      end
    end
  end
end
