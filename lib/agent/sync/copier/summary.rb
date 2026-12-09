# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # What one copy run did, counted four ways.
      # Each entry of the copy table produces one, and the run adds them up.
      #
      # @!attribute [r] copied
      #   @return [Integer] items written, or that would be under a dry run
      # @!attribute [r] existing
      #   @return [Integer] items already installed and left alone
      # @!attribute [r] skipped
      #   @return [Integer] entries with nothing to copy from
      # @!attribute [r] conflicts
      #   @return [Integer] entries refused because their target already exists
      Summary = Data.define(:copied, :existing, :skipped, :conflicts) do
        # @return [Summary] the run before any entry has been looked at
        def self.zero = new(copied: 0, existing: 0, skipped: 0, conflicts: 0)

        # @param other [Summary]
        # @return [Summary] both counts added together
        def +(other)
          self.class.new(**to_h.merge(other.to_h) { |_key, mine, theirs| mine + theirs })
        end

        # @return [Boolean] whether anything installed was left as it was,
        #   which is what --force would have replaced
        def kept_anything? = (existing + conflicts).positive?

        # @return [String] the one-line total printed at the end of a run
        def to_s
          "copied #{copied}   already there #{existing}   skipped #{skipped}   conflicts #{conflicts}"
        end
      end
    end
  end
end
