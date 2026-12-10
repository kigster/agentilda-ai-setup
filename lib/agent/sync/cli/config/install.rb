# frozen_string_literal: true

require "fileutils"
require "tmpdir"

module Agent
  module Sync
    module CLI
      module Config
        # Seeds the machine's configuration under $HOME from the template. A
        # file there outlives any one checkout or gem version, which is why
        # the configuration lives there rather than beside the code.
        #
        # The JSON schema goes beside it on every run, even when the
        # configuration is already in place: the file's first line points
        # editors at `./configuration.schema.json`, and the schema belongs to
        # the installed gem, so a newer gem brings a newer schema.
        class Install < Command
          desc "Copy configuration.example.yml to ~/.local/config/openlanes-configuration.yml, with its JSON schema"

          option :overwrite, type: :boolean, default: false,
                             desc: "Replace an existing configuration, backing it up to a temp directory first"
          option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"

          example ["", "--overwrite"]

          # @param overwrite [Boolean]
          # @param dry_run [Boolean]
          # @return [void]
          def call(overwrite:, dry_run:, **)
            target = paths.home_config
            copy_schema(File.dirname(target), dry_run:)
            return reporter.ok("#{tilde(target)} is already in place") if File.file?(target) && !overwrite
            return reporter.note("would copy #{paths.example_config} to #{tilde(target)}") if dry_run

            back_up(target) if File.file?(target)
            FileUtils.mkdir_p(File.dirname(target))
            FileUtils.cp(paths.example_config, target)
            reporter.ok("copied configuration.example.yml to #{tilde(target)}")
            reporter.note("next: agent-sync config edit, then agent-sync install")
          end

          private

          # @param dir [String] where the configuration lives
          # @param dry_run [Boolean]
          # @return [void]
          def copy_schema(dir, dry_run:)
            schema = File.join(dir, File.basename(paths.config_schema))
            return reporter.note("would copy #{File.basename(schema)} to #{tilde(dir)}") if dry_run

            FileUtils.mkdir_p(dir)
            FileUtils.cp(paths.config_schema, schema)
            reporter.ok("copied #{File.basename(schema)} to #{tilde(dir)}")
          end

          # @param target [String] the file about to be replaced
          # @return [void]
          def back_up(target)
            backup = File.join(Dir.mktmpdir("openlanes-configuration-"), File.basename(target))
            FileUtils.cp(target, backup)
            reporter.ok("backed up #{tilde(target)} to #{backup}")
          end

          # @param path [String]
          # @return [String] path with the home directory spelled ~
          def tilde(path) = path.sub(/\A#{Regexp.escape(paths.home)}/, "~")
        end
      end
    end
  end
end
