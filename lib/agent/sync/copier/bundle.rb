# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # A copy-table row assembled from files that live in more than one place,
      # installed as one directory. ~/.agents/bin is the one that needs it: the
      # gem's resources/bin scripts and its exe/pr-review-labels land side by side.
      #
      # It answers to the same questions as {Entry}, so the copy treats the two alike.
      #
      # @!attribute [r] label
      #   @return [String] the directory under ~/.agents
      # @!attribute [r] files
      #   @return [Array<String>] every file that belongs in it, present or not
      Bundle = Data.define(:label, :files) do
        # @return [Boolean] never: everything in a bundle ships with the gem
        def generated? = false

        # @return [Boolean] whether at least one of its files exists
        def present? = items.any?

        # @return [Boolean] always, since a bundle is installed as a directory
        def directory? = true

        # @return [Array<String>] the files that exist, in the order given
        def items = files.select { File.file?(it) }

        # @return [String] where its files come from, for the line that reports the copy
        def origin = files.map { File.dirname(it) }.uniq.join(", ")
      end
    end
  end
end
