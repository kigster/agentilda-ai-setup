# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # The running count behind a {Summary}. Kept mutable and separate so the
      # steps of one run can share it, while what the caller gets back is a
      # frozen value it cannot change under the run's feet.
      class Tally
        # @return [void]
        def initialize
          @counts = Summary.members.to_h { [it, 0] }
        end

        # Count one more outcome of the given kind.
        #
        # @param key [Symbol] one of {Summary.members}
        # @return [Integer] the new count
        # @raise [KeyError] when key is not a Summary member, so a typo fails loudly
        def bump(key) = counts[key] = counts.fetch(key) + 1

        # @return [Summary] the counts so far, frozen
        def summary = Summary.new(**counts)

        private

        # @return [Hash{Symbol => Integer}]
        attr_reader :counts
      end
    end
  end
end
