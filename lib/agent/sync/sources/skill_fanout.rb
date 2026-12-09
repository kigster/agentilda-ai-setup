# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # Links skills into skills/, one symlink per skill. Every skill a run
      # installs goes through here, whatever kind of source it came from, so
      # the filter and the manifest owner cannot be applied in one path and
      # forgotten in another.
      class SkillFanout
        # @param linker [Linker]
        # @param reporter [Reporter]
        # @param skills [String] the skills/ directory
        def initialize(linker:, reporter:, skills:)
          @linker = linker
          @reporter = reporter
          @skills = skills
        end

        # A skill is any directory with `SKILL.md` at its root; that is the
        # actual boundary, not a fixed depth. `mattpocock/skills` sorts its
        # skills one level deeper, under a category (`engineering/ask-matt`); a
        # different source might not. Recursing until `SKILL.md` turns up finds
        # a skill exactly where it is instead of encoding one source's layout
        # as if it were universal.
        #
        # @param dir [String]
        # @param depth [Integer] recursion guard; five is generous for a category tree
        # @return [Array<String>] absolute paths of skill directories found
        def find(dir, depth: 5)
          return [] unless File.directory?(dir)
          return [dir] if File.file?(File.join(dir, "SKILL.md"))
          return [] if depth.zero?

          Dir.children(dir).sort.reject { it.start_with?(".") }.flat_map do |name|
            child = File.join(dir, name)
            File.directory?(child) ? find(child, depth: depth - 1) : []
          end
        end

        # @param source [Source] whose filter and owner apply
        # @param skill_dirs [Array<String>]
        # @param label [String, nil] what the line says the skill came from
        # @return [void]
        def link(source, skill_dirs, label: nil)
          admitted(source, skill_dirs, "skills").each do |skill_dir|
            name = File.basename(skill_dir)
            next unless linker.link(skill_dir, File.join(skills, name), owner: source.name)

            reporter.ok("skills/#{name} <- #{source.name}#{" (#{label})" if label}")
          end
        end

        # Narrow what a source installs down to what its filter admits, and say
        # what fell out. "Why is that skill missing" has to be answerable from
        # the run that dropped it, otherwise a filter is just an unexplained gap.
        #
        # @param source [Source]
        # @param dirs [Array<String>] every directory of that kind found in the source
        # @param kind [String] "skills" or "plugins"
        # @return [Array<String>] the ones the filter admits
        def admitted(source, dirs, kind)
          summary = source.filter_summary(kind)
          return dirs unless summary

          kept, dropped = dirs.partition { source.wants?(kind, File.basename(it)) }
          unless dropped.empty?
            names = dropped.map { File.basename(it) }.sort
            shown = names.first(10).join(", ")
            shown += " (+#{names.size - 10} more)" if names.size > 10
            reporter.note("#{source.name}: #{summary} skipped #{dropped.size} of #{dirs.size}: #{shown}")
          end
          kept
        end

        private

        # @return [Linker]
        attr_reader :linker

        # @return [Reporter]
        attr_reader :reporter

        # @return [String]
        attr_reader :skills
      end
    end
  end
end
