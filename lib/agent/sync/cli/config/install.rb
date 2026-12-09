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
        class Install < Command
          desc "Copy configuration.example.yml to ~/.local/config/openlanes-configuration.yml"

          option :overwrite, type: :boolean, default: false,
                             desc: "Replace an existing configuration, backing it up to a temp directory first"
          option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"

          example ["", "--overwrite"]

          # @param overwrite [Boolean]
          # @param dry_run [Boolean]
          # @return [void]
          def call(overwrite:, dry_run:, **)
            target = paths.home_config
            return reporter.ok("#{tilde(target)} is already in place") if File.file?(target) && !overwrite
            return reporter.note("would copy #{paths.example_config} to #{tilde(target)}") if dry_run

            back_up(target) if File.file?(target)
            FileUtils.mkdir_p(File.dirname(target))
            FileUtils.cp(paths.example_config, target)
            reporter.ok("copied configuration.example.yml to #{tilde(target)}")
            reporter.note("next: agent-sync config edit, then agent-sync install")
          end

          private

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
