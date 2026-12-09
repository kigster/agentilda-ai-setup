# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # Links each top-level folder of ~/.agents into ~/.claude: as one link for
      # the whole folder, or, where ~/.claude already has a real directory of
      # that name and the folder is in {DESCEND_DIRS}, one link per child.
      class SharedFolders
        # @param context [Context]
        def initialize(context)
          @context = context
        end

        # @return [void]
        def call
          reporter.say(reporter.paint("Shared folders", 1))
          Dir.glob("*/", base: paths.agents).sort.each { folder(it.chomp("/")) }
        end

        private

        # @return [Context]
        attr_reader :context

        # @return [Paths]
        def paths = context.paths

        # @return [Reporter]
        def reporter = context.reporter

        # @return [Link]
        def link = Link.new(context)

        # @param name [String] a top-level folder of ~/.agents
        # @return [void]
        def folder(name)
          return skip("#{name} not shared") if SKIP_DIRS.include?(name)

          source = File.join(paths.agents, name)
          dest = File.join(paths.claude, name)
          return link.call(source:, dest:, label: "~/.claude/#{name}") unless File.directory?(dest) && !File.symlink?(dest)
          return skip("#{name} already a real directory in ~/.claude") unless DESCEND_DIRS.include?(name)

          descend(name, source, dest)
        end

        # A real directory already there: link its children instead of
        # replacing it, then sweep out links whose target ~/.agents no longer has.
        # A source child that is itself a dangling link is passed over: there
        # is nothing to link to.
        #
        # @param name [String]
        # @param source [String]
        # @param dest [String]
        # @return [void]
        def descend(name, source, dest)
          reporter.say("  #{reporter.paint("#{name} is a real directory, linking its children", 2)}")
          children(source).select { File.exist?(File.join(source, it)) }.each do |child|
            link.call(source: File.join(source, child), dest: File.join(dest, child), label: "  #{name}/#{child}")
          end
          pruner = Pruner.new(context)
          children(dest).each { pruner.call(File.join(dest, it), "  #{name}/#{it}") }
        end

        # @param dir [String]
        # @return [Array<String>] visible entry names, sorted, the way a shell glob lists them
        def children(dir) = Dir.children(dir).reject { it.start_with?(".") }.sort

        # @param message [String]
        # @return [void]
        def skip(message)
          context.tally.bump(:skipped)
          reporter.note(message)
        end
      end
    end
  end
end
