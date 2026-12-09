# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # The text a symlink should hold to reach its source relative to $HOME.
      #
      # Counts how deep the link sits below $HOME and prefixes that many "../",
      # so ~/.claude/skills/foo yields ../../.agents/skills/foo. That matches
      # the links already on disk, and survives the tree being cloned under a
      # different $HOME, which an absolute path does not.
      module RelativeTarget
        # @param dest [String] where the link goes
        # @param source [String] what it should reach
        # @param home [String] the home directory both are measured from
        # @return [String] a relative target when both sit under home, else the
        #   absolute source, since no number of "../" is right for a path
        #   outside home
        def self.call(dest:, source:, home:)
          dir = relative_to(home, File.dirname(dest))
          rel = relative_to(home, source)
          return source unless dir && rel

          ("../" * dir.split("/").count { !it.empty? }) + rel
        end

        # @param home [String]
        # @param path [String]
        # @return [String, nil] path below home without the leading slash, ""
        #   for home itself, nil when path is not under home
        def self.relative_to(home, path)
          return "" if path == home

          path.delete_prefix("#{home}/") if path.start_with?("#{home}/")
        end
        private_class_method :relative_to
      end
    end
  end
end
