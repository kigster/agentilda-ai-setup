# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # The shared shape of `agents` and `executables`: report, install or
      # update the entries one block of the configuration lists. A subclass
      # names the block.
      class Tools < Command
        # The verbs a person types; `list` is the library's report, which
        # takes no verb.
        VERBS = %w[list install update].freeze

        argument :verb, desc: "list (the default) reports, install installs what is missing, update runs each update: line"
        argument :names, type: :array, desc: "Only these entries; every entry when none is named"

        option :reinstall, type: :boolean, default: false, desc: "With install: run the installer even for an entry already here"
        option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"

        # @param verb [String, nil]
        # @param names [Array<String>, nil]
        # @param reinstall [Boolean]
        # @param dry_run [Boolean]
        # @return [void]
        # @raise [UsageError] for a verb outside {VERBS}
        def call(verb: nil, names: [], reinstall: false, dry_run: false, **)
          verb ||= "list"
          raise UsageError, "unknown verb #{verb.inspect}, expected #{VERBS.join(", ")}" unless VERBS.include?(verb)

          Sources.new(paths:, reporter:)
                 .tools(kind, verb == "list" ? nil : verb, Array(names), dry_run:, force: reinstall)
        end

        private

        # @return [String] "agents" or "executables", the configuration block
        def kind = raise(NotImplementedError, "#{self.class} must name its block")
      end
    end
  end
end
