# frozen_string_literal: true

require "json"
require "json_schemer"
require "yaml"

module Agent
  module Sync
    # Checks a configuration file against resources/configuration.schema.json,
    # the same schema an editor reads.
    class ConfigurationSchema
      # @param schema_path [String] the JSON schema
      def initialize(schema_path)
        @schema_path = schema_path
      end

      # @param config_path [String] a YAML configuration
      # @return [Array<String>] one line per violation, "<pointer> <keyword>"; empty when valid
      # @raise [ConfigError] when the file is missing or is not YAML
      def errors(config_path)
        raise ConfigError, "no configuration at #{config_path}" unless File.file?(config_path)

        schemer.validate(YAML.safe_load_file(config_path)).map do |e|
          "#{e["data_pointer"].then { it.empty? ? "/" : it }} #{e["type"]}"
        end
      rescue Psych::SyntaxError => e
        raise ConfigError, "#{config_path} is not valid YAML: #{e.message}"
      end

      # @param config_path [String] a YAML configuration
      # @return [void]
      # @raise [ConfigError] when the file is missing, not YAML, or breaks the schema
      def check!(config_path)
        found = errors(config_path)
        return if found.empty?

        raise ConfigError, "#{config_path} breaks the schema:\n#{found.map { "  #{it}" }.join("\n")}"
      end

      private

      # @return [String]
      attr_reader :schema_path

      # @return [JSONSchemer::Schema]
      def schemer = @schemer ||= JSONSchemer.schema(JSON.parse(File.read(schema_path)))
    end
  end
end
