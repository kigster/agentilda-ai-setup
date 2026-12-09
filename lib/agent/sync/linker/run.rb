# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Linker
      # One linking run, step by step: the gems, the source check, the two
      # instruction links, the shared folders, and the closing tally.
      class Run
        # @param context [Context]
        # @param runner [#system, nil] passed to {RequiredGems}; nil installs no gems
        def initialize(context, runner:)
          @context = context
          @runner = runner
        end

        # @return [Summary]
        # @raise [MissingSourceError]
        def call
          RequiredGems.new(context, runner:).call if runner
          header
          return context.tally.summary unless source_present?

          FileUtils.mkdir_p(paths.claude) unless context.dry_run
          instructions
          SharedFolders.new(context).call
          footer(context.tally.summary)
        end

        private

        # @return [Context]
        attr_reader :context
        # @return [#system, nil]
        attr_reader :runner

        # @return [Paths]
        def paths = context.paths

        # @return [Reporter]
        def reporter = context.reporter

        # @return [Link]
        def link = Link.new(context)

        # @return [void]
        def header
          reporter.say
          reporter.say(reporter.paint("Linking #{paths.agents} into #{paths.claude}", 1))
          reporter.say(reporter.paint("dry run, nothing will be written", 33)) if context.dry_run
          reporter.say
        end

        # Missing is fatal for a real run and expected for a previewed one: under
        # dry run the copy has not created ~/.agents yet, and refusing to preview
        # this step because the one before was only previewed helps nobody.
        #
        # @return [Boolean] whether there is anything to link
        # @raise [MissingSourceError]
        def source_present?
          unless File.directory?(paths.agents)
            raise MissingSourceError, "#{paths.agents} does not exist; the install copy puts it there" unless context.dry_run

            reporter.note("#{paths.agents} does not exist yet; the install copy creates it")
            return false
          end
          raise MissingSourceError, "no AGENTS.md in #{File.dirname(agents_md)}" unless File.file?(agents_md)

          true
        end

        # @return [String]
        def agents_md = File.join(paths.agents, "config", "AGENTS.md")

        # The two links every agent reads its instructions through. They are the
        # only ones that move a real file aside to get made, because a real file
        # there is exactly what stops the instructions reaching anyone.
        #
        # @return [void]
        def instructions
          reporter.say(reporter.paint("Instructions", 1))
          link.call(source: agents_md, dest: File.join(paths.home, "AGENTS.md"), label: "~/AGENTS.md", backup: true)
          link.call(source: agents_md, dest: File.join(paths.claude, "CLAUDE.md"), label: "~/.claude/CLAUDE.md", backup: true)
          reporter.say
        end

        # @param summary [Summary]
        # @return [Summary] the same summary, for call to return
        def footer(summary)
          reporter.say
          reporter.say("  #{reporter.paint(summary.to_s, 1)}")
          if summary.conflicts?
            reporter.say
            reporter.say("  #{reporter.paint("Some targets were left alone. Nothing real is ever overwritten;", 33)}")
            reporter.say("  #{reporter.paint("move them aside yourself, or re-run with --force for wrong symlinks.", 33)}")
          end
          reporter.say
          summary
        end
      end
    end
  end
end
