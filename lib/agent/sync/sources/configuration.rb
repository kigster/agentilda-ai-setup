# frozen_string_literal: true

require "yaml"

module Agent
  module Sync
    class Sources
      # A configuration file, read and checked in full on load, so a run
      # refuses a bad file before it has written anything, and every verb
      # refuses the same files: `list` reporting the sources cleanly while
      # `agents` would have refused the same file is a way to believe a typo
      # is fine.
      class Configuration
        # @param file [String, nil] the YAML file; nil or missing reads as empty
        # @return [Configuration]
        # @raise [ConfigError] when the file is not a mapping, carries an unknown key, or is not YAML
        def self.load(file)
          document = file && File.file?(file) ? YAML.safe_load_file(file) || {} : {}
          new(document)
        rescue Psych::SyntaxError => e
          raise ConfigError, e.message
        end

        # @param document [Object] the parsed YAML
        # @raise [ConfigError] when it is not a mapping or carries an unknown key
        def initialize(document)
          # Half an edit is often a bare scalar or a list, and `keys` on either
          # would end the run on a NoMethodError rather than say what is wrong.
          raise ConfigError, "the top level is a #{document.class.name.downcase}, not a mapping of keys" unless document.is_a?(Hash)

          check_keys(document)
          @sources = Array(document["sources"]).map { Source.from_yaml(it) }
          @blocks = Vocabulary::TOOL_KINDS.to_h { |kind| [kind, Array(document[kind]).map { Tool.from_yaml(kind, it) }] }
        end

        # @return [Array<Source>]
        attr_reader :sources

        # @param kind [String] "agents" or "executables"
        # @return [Array<Tool>]
        def tools(kind) = blocks.fetch(kind)

        # Every agent this machine should be considered to have a reader in:
        # the `agents:` block. `executables:` is deliberately not part of this;
        # `bt` being on this machine says nothing about who would read a skill.
        #
        # Empty means the configuration has no `agents:` block at all, and
        # targeting is then inert rather than exclusive: a file written before
        # targeting existed should not suddenly install nothing.
        #
        # @return [Array<String>]
        def known_agents = tools("agents").map(&:name)

        private

        # @return [Hash{String => Array<Tool>}]
        attr_reader :blocks

        # Unknown keys first, everywhere, so a misspelled key is named as one
        # rather than reported as whatever its absence breaks.
        #
        # @param document [Hash]
        # @return [void]
        def check_keys(document)
          Vocabulary.reject_unknown_keys(document, Vocabulary::TOP_LEVEL_KEYS, "keys nothing reads at the top level")
          Vocabulary::TOOL_KINDS.each { check_entries(document[it], Vocabulary::TOOL_KEYS) }
          check_entries(document["sources"], Vocabulary::SOURCE_KEYS)
        end

        # @param entries [Array<Hash>, nil]
        # @param allowed [Array<String>]
        # @return [void]
        def check_entries(entries, allowed)
          Array(entries).grep(Hash).each do |entry|
            Vocabulary.reject_unknown_keys(entry, allowed, "#{entry["name"]}: keys nothing reads")
          end
        end
      end
    end
  end
end
