# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # How a path reads in the output: relative to the work directory when it
      # is inside it, `~/…` when it is under $HOME, absolute otherwise.
      #
      # @!attribute [r] work
      #   @return [String] the work directory, as this run spells it
      # @!attribute [r] home
      #   @return [String] the user's home directory
      Labels = Data.define(:work, :home) do
        # @param path [String]
        # @return [String] `.sources/up`, `skills/alpha`, or the path as given
        def short(path) = path.delete_prefix("#{work}/")

        # @param path [String]
        # @return [String] the path with $HOME spelled `~`
        def tilde(path) = path.sub(%r{\A#{Regexp.escape(home)}(?=/|\z)}, "~")
      end
    end
  end
end
