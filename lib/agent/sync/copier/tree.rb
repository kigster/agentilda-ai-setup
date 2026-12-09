# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Copier
      # A recursive copy that resolves every symlink on the way in, the Ruby
      # form of `cp -RL`. The sources build makes skills/ out of links into
      # .sources/, and a copy of those links would point back at a work dir
      # ~/.agents is meant to stop depending on.
      module Tree
        module_function

        # @param from [String] a file, a directory, or a link to either
        # @param to [String] where its resolved contents land
        # @return [void]
        # @raise [Error] when something cannot be read, a dangling link most often
        def copy(from, to)
          copy_resolved(from, to)
        rescue SystemCallError => e
          raise Error, "could not copy #{from}: #{e.message}"
        end

        # @param from [String]
        # @param to [String]
        # @return [void]
        def copy_resolved(from, to)
          return copy_file(from, to) unless File.directory?(from)

          FileUtils.mkdir_p(to)
          Dir.children(from).each { copy_resolved(File.join(from, it), File.join(to, it)) }
        end

        # The mode is set from the resolved file, so a script reached through a
        # link stays executable without inheriting the link's own permissions.
        #
        # @param from [String]
        # @param to [String]
        # @return [void]
        def copy_file(from, to)
          FileUtils.mkdir_p(File.dirname(to))
          FileUtils.cp(from, to)
          File.chmod(File.stat(from).mode & 0o7777, to)
        end
        private_class_method :copy_resolved, :copy_file
      end
    end
  end
end
