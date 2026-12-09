# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # What `list` prints: every configured source with its origin and state,
      # then how many paths each owner holds. Rendered as a string, so the
      # caller decides which stream it goes to.
      class Listing
        # @param reporter [Reporter] for colour
        # @param runner [Runner] asks git which commit a clone is on
        # @param staging [String] the staging directory
        def initialize(reporter:, runner:, staging:)
          @reporter = reporter
          @runner = runner
          @staging = staging
        end

        # @param sources [Array<Source>]
        # @param manifest [Manifest]
        # @param config_label [String] where to add a source, said when there is none
        # @return [String]
        def render(sources, manifest, config_label:)
          lines = [bold("Configured sources")]
          lines.concat(sources.empty? ? [note("none — add one to #{config_label}")] : sources.flat_map { describe(it) })
          lines << "" << bold("Installed, by owner")
          owners = manifest.owners
          lines.concat(owners.empty? ? [note("nothing installed yet — install first")] : owners.sort.map { |owner, count| "  #{owner.ljust(14)} #{count}" })
          lines.join("\n") << "\n"
        end

        private

        # @return [Reporter]
        attr_reader :reporter

        # @return [Runner]
        attr_reader :runner

        # @return [String]
        attr_reader :staging

        # @param source [Source]
        # @return [Array<String>]
        def describe(source)
          extras = source.filter_summaries + [source.adopt_summary].compact
          ["  #{source.name.ljust(14)} #{source.type.ljust(7)} #{origin(source)}  [#{state(source)}]"] +
            extras.map { "  #{" ".ljust(14)} #{reporter.paint(it, 2)}" }
        end

        # @param source [Source]
        # @return [String] where this source comes from
        def origin(source) = source.command? ? "$ #{source.install}" : source.repo.to_s

        # A cloned repository can say which commit it is on; a command can only
        # say whether it has left anything behind.
        #
        # @param source [Source]
        # @return [String]
        def state(source)
          checkout = Checkout.new(source:, staging:)
          return checkout.content? ? "installed" : "not run" if source.command?

          revision(checkout)&.slice(0, 8) || "not cloned"
        end

        # @param checkout [Checkout]
        # @return [String, nil] the commit checked out
        def revision(checkout)
          return nil unless checkout.repo?

          head, _err, status = runner.capture("git", "-C", checkout.dir, "rev-parse", "HEAD")
          status.success? ? head.strip : nil
        end

        # @param text [String]
        # @return [String]
        def bold(text) = reporter.paint(text, 1)

        # @param text [String]
        # @return [String]
        def note(text) = "  #{reporter.paint("·", 2)} #{text}"
      end
    end
  end
end
