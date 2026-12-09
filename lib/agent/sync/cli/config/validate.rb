# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      module Config
        # Checks the configuration in use against the JSON schema.
        class Validate < Command
          desc "Check the configuration against configuration.schema.json"

          argument :file, required: false, desc: "The file to check; defaults to the configuration in use"

          example ["", "~/.openlanes-configuration.yml"]

          # @param file [String, nil]
          # @return [void]
          # @raise [ConfigError] when the file breaks the schema
          def call(file: nil, **)
            target = file || paths.config_file
            ConfigurationSchema.new(paths.config_schema).check!(target)
            reporter.ok("#{target} is valid")
          end
        end
      end
    end
  end
end
