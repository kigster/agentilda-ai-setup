# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # What one linking run did, counted per outcome. The CLI reads it back to
      # decide what to say; nothing in it is ever written to disk.
      #
      # @!attribute [r] linked
      #   @return [Integer] links created or repointed
      # @!attribute [r] already
      #   @return [Integer] links that were already correct
      # @!attribute [r] skipped
      #   @return [Integer] folders deliberately not linked
      # @!attribute [r] pruned
      #   @return [Integer] dangling links into ~/.agents that were removed
      # @!attribute [r] conflicts
      #   @return [Integer] targets left alone because something real or foreign was there
      Summary = Data.define(:linked, :already, :skipped, :pruned, :conflicts) do
        # @return [Boolean] whether anything was left alone that a human should look at
        def conflicts? = conflicts.positive?

        # @return [String] the closing tally line, uncoloured
        def to_s = members.map { |key| "#{key} #{public_send(key)}" }.join("   ")
      end
    end
  end
end
