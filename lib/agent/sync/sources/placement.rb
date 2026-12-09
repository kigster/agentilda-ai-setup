# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # Puts what a fetched source carries into skills/ and plugins/, the way
      # its type says to.
      class Placement
        # The manifest owner of the skills authored in this gem.
        #
        # @return [String]
        OWN = "resources/skills"

        # What a dry run says about a source whose content is not there yet,
        # by type, each formatted with the source's name.
        #
        # @return [Hash{String => String}]
        PREVIEW = {
          "skills" => "%<name>s: not cloned yet — would install its skills after cloning",
          "plugin" => "%<name>s: not cloned yet — would install as plugins/%<name>s after cloning",
          "plugins" => "%<name>s: not cloned yet — would install every bundle under it after cloning"
        }.freeze

        # @param linker [Linker]
        # @param reporter [Reporter]
        # @param paths [Paths]
        # @param labels [Labels]
        # @param dry_run [Boolean]
        def initialize(linker:, reporter:, paths:, labels:, dry_run:)
          @linker = linker
          @reporter = reporter
          @paths = paths
          @labels = labels
          @dry_run = dry_run
          @fanout = SkillFanout.new(linker:, reporter:, skills: paths.skills)
          @bundles = BundleCopier.new(linker:, fanout:, reporter:, plugins: paths.plugins, dry_run:)
        end

        # Skills authored in this gem. Always linked, never copied: an edit to
        # resources/skills/foo should not need a re-run to show up.
        #
        # @return [Array<String>] [{OWN}] when there is a directory to reconcile, and so to prune against
        def own_skills
          dir = paths.skills_source
          return [] unless File.directory?(dir)

          Dir.children(dir).sort.reject { it.start_with?(".") }.each do |name|
            src = File.join(dir, name)
            next unless File.directory?(src)

            reporter.ok("skills/#{name} -> #{OWN}/#{name}") if linker.link(src, File.join(paths.skills, name), owner: OWN)
          end
          [OWN]
        end

        # A framework is handled before anything looks for content, because it
        # has none to look for: it installed itself wherever it pleased.
        #
        # @param checkout [Checkout] a source that has just been fetched
        # @return [String, nil] the owner whose contents were enumerated in full, and so can be pruned against
        def place(checkout)
          source = checkout.source
          return adopt_nothing(source) if source.framework?
          return report_missing(checkout) unless checkout.content?

          case source.type
          when "skills" then place_skills(checkout)
          when "plugin" then bundles.copy(checkout.content_dir, source.name, source)
          when "plugins" then bundles.copy_all(checkout.content_dir, source)
          when "command" then place_command(checkout)
          end
          source.name
        end

        private

        # @return [Linker]
        attr_reader :linker

        # @return [Reporter]
        attr_reader :reporter

        # @return [Paths]
        attr_reader :paths

        # @return [Labels]
        attr_reader :labels

        # @return [Boolean]
        attr_reader :dry_run

        # @return [SkillFanout]
        attr_reader :fanout

        # @return [BundleCopier]
        attr_reader :bundles

        # @param checkout [Checkout]
        # @return [void]
        def place_skills(checkout)
          source = checkout.source
          found = fanout.find(checkout.content_dir)
          reporter.note("#{source.name}: no SKILL.md found anywhere under #{source.path || "."}") if found.empty?
          fanout.link(source, found)
        end

        # What a command wrote, adopted. The command has already run by the
        # time this is called, so from here on a command source is an ordinary
        # directory of skills and bundles, reconciled and pruned like any
        # other.
        #
        # @param checkout [Checkout]
        # @return [void]
        def place_command(checkout)
          source = checkout.source
          fanout.link(source, fanout.find(checkout.skills_root), label: "command") if source.adopts?("skills") && File.directory?(checkout.skills_root)
          bundles.copy_all(checkout.plugins_root, source) if source.adopts?("plugins") && File.directory?(checkout.plugins_root)
        end

        # Said so the run accounts for every source it was given, even the one
        # it takes nothing from.
        #
        # Its name comes back as fully enumerated, which it is: the set of what
        # agent-sync took from it is empty, every time. A source that used to
        # be `type: command` and became a framework therefore has its old links
        # pruned, rather than left behind with nothing left to own them.
        #
        # @param source [Source]
        # @return [String] the source's name
        def adopt_nothing(source)
          reporter.note("#{source.name}: installed by its own command; agent-sync adopts nothing from it")
          source.name
        end

        # @param checkout [Checkout]
        # @return [nil] nothing was enumerated
        def report_missing(checkout)
          source = checkout.source
          short = labels.short(checkout.content_dir)
          if source.command?
            message = dry_run ? "would install whatever the command writes into #{short}" : "the command wrote nothing to #{short} — it may need `-g` dropped, or `path:` set"
            dry_run ? reporter.note("#{source.name}: #{message}") : reporter.bad("#{source.name}: #{message}")
          elsif dry_run
            reporter.note(format(PREVIEW.fetch(source.type), name: source.name))
          else
            reporter.bad("#{source.name}: #{short} does not exist — check `path` in configuration.yml")
          end
          nil
        end
      end
    end
  end
end
