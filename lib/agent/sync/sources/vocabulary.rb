# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # Every word configuration.yml may use, and the refusal for a word it may
      # not.
      #
      # A key outside these lists is a typo, and a typo silently ignored is the
      # quiet failure this whole installer is built against: `include_skils` on
      # a source does not narrow anything, and without this the run installs
      # everything and reports success.
      #
      # configuration.schema.json states the same rule for editors and for the
      # suite, as `unevaluatedProperties: false`. The two are kept honest by a
      # spec that feeds the same bad configurations to both and requires them
      # to agree.
      module Vocabulary
        # @return [Array<String>] keys the top level of the file may carry
        TOP_LEVEL_KEYS = %w[agents executables sources].freeze

        # @return [Array<String>] keys an `agents:` or `executables:` entry may carry
        TOOL_KEYS = %w[name installer exists update].freeze

        # @return [Array<String>] keys a `sources:` entry may carry
        SOURCE_KEYS = %w[name type repo path install adopt
                         include_skills exclude_skills include_plugins exclude_plugins
                         agents exclude_agents].freeze

        # @return [Array<String>] the source types something implements
        TYPES = %w[skills plugin plugins command framework].freeze

        # Types fetched by running `install:` rather than by cloning. Both run
        # it the same way; they differ only in what is adopted afterwards.
        #
        # @return [Array<String>]
        RUNNERS = %w[command framework].freeze

        # Keys that only narrow what a source hands over. A `type: framework`
        # source installs wherever it pleases and hands over nothing, so each of
        # these on one would be read by nobody.
        #
        # @return [Array<String>]
        ADOPTION_KEYS = %w[path adopt include_skills exclude_skills include_plugins exclude_plugins].freeze

        # The two things a source can hand over. Both by default: a command that
        # writes a plugin bundle and some loose skills is handing over both, and
        # silently taking half would be a surprise.
        #
        # @return [Array<String>]
        ADOPTABLE = %w[skills plugins].freeze

        # Types for which `adopt:` is a real question. A `type: skills` source
        # has nothing but skills to give.
        #
        # @return [Array<String>]
        ADOPTERS = %w[command plugin plugins].freeze

        # The two blocks of installable binaries, in the order a run installs
        # them. Agents first because `agents:` on a source is matched against
        # that block and nothing else; executables second because one of them is
        # often what a source's `install:` line calls, and `bt setup skills`
        # cannot run before `bt` exists. Sources come after both.
        #
        # @return [Array<String>]
        TOOL_KINDS = %w[agents executables].freeze

        # @return [Array<String>] the verbs `agents` and `executables` take
        TOOL_VERBS = %w[install update].freeze

        # Where a command's output is looked for, relative to the directory it
        # ran in, in the order they are tried.
        #
        # `npx skills add` without `-g` writes `./.claude/skills/<name>`;
        # Braintrust's `bt setup skills` writes `./.agents/skills/<name>` even
        # when told `--agent claude`. Two installers, two roots, so this is a
        # list rather than one convention. `path:` overrides it for a command
        # that does something else again.
        #
        # @return [Array<String>]
        COMMAND_ROOTS = %w[.claude .agents].freeze

        module_function

        # Refuses a key nothing reads, suggesting the nearest known one.
        #
        # @param hash [Hash] the entry as written
        # @param allowed [Array<String>] every key it may carry
        # @param what [String] how to name it in the refusal
        # @return [void]
        # @raise [ConfigError] when the entry carries an unknown key
        def reject_unknown_keys(hash, allowed, what)
          unknown = hash.keys.map(&:to_s) - allowed
          return if unknown.empty?

          near = unknown.filter_map do |key|
            match = allowed.min_by { distance(key, it) }
            "#{key} (did you mean #{match}?)" if match && distance(key, match) <= 3
          end
          named = near.empty? ? unknown.join(", ") : near.join(", ")
          raise ConfigError, "#{what}: #{named}. Known keys: #{allowed.join(", ")}"
        end

        # Levenshtein distance. Small enough to write out rather than depend on.
        #
        # @param from [String]
        # @param to [String]
        # @return [Integer]
        def distance(from, to)
          rows = (0..to.length).to_a
          from.each_char.with_index do |ch, i|
            previous = rows
            rows = [i + 1]
            to.each_char.with_index do |other, j|
              rows << [rows[j] + 1, previous[j + 1] + 1, previous[j] + (ch == other ? 0 : 1)].min
            end
          end
          rows.last
        end
      end
    end
  end
end
