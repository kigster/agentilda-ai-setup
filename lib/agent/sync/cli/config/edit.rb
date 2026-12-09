# frozen_string_literal: true

require "rbconfig"
require "shellwords"

module Agent
  module Sync
    module CLI
      module Config
        # Opens the configuration in $EDITOR, then validates what was saved.
        class Edit < Command
          desc "Open the configuration in $EDITOR, then validate it"

          # @return [void]
          # @raise [ConfigError] when there is nothing to edit, or the edit breaks the schema
          def call(**)
            target = paths.config_file
            raise ConfigError, "no configuration yet: run `agent-sync config install` first" unless File.file?(target)

            system(*editor, target) || raise(Error, "the editor exited with an error")
            ConfigurationSchema.new(paths.config_schema).check!(target)
            reporter.ok("#{target} is valid")
          end

          private

          # $EDITOR when set; otherwise the desktop's opener, which returns
          # before anything is saved, so only a terminal editor is waited on.
          #
          # @return [Array<String>] the command line, minus the file
          # @raise [Error] when there is neither
          def editor
            from_env = ENV.fetch("EDITOR", "").strip
            return Shellwords.split(from_env) unless from_env.empty?
            return ["open", "-W", "-t"] if RbConfig::CONFIG["host_os"].include?("darwin")

            raise Error, "set $EDITOR to edit #{paths.config_file}"
          end
        end
      end
    end
  end
end
