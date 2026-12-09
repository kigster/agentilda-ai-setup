# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # What goes into ~/.agents, and under which name.
      #
      # The names reproduce the layout Linker already expects, which is the
      # whole point of flattening here: config/AGENTS.md keeps its directory
      # because that is where Linker looks for it.
      module Table
        module_function

        # @param paths [Paths]
        # @return [Array<Entry, Bundle>] every row, in the order they are copied
        def for(paths)
          [
            Entry.new(label: "config/AGENTS.md", source: File.join(paths.resources, "config", "AGENTS.md")),
            Entry.new(label: "commands", source: File.join(paths.resources, "commands")),
            Entry.new(label: "context", source: File.join(paths.resources, "context")),
            Entry.new(label: "skills", source: paths.skills, generated: true),
            Entry.new(label: "plugins", source: paths.plugins, generated: true),
            Bundle.new(label: "bin", files: bin_files(paths))
          ]
        end

        # The scripts that belong on PATH: whatever resources/bin holds, plus
        # pr-review-labels, which stays in exe/ because the gem runs it too.
        #
        # @param paths [Paths]
        # @return [Array<String>]
        def bin_files(paths)
          scripts = Dir.glob(File.join(paths.resources, "bin", "*"))
          scripts + [File.join(File.dirname(paths.resources), "exe", "pr-review-labels")]
        end
      end
    end
  end
end
