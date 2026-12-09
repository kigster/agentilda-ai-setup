# frozen_string_literal: true

require "fileutils"
require "shellwords"

module Agent
  module Sync
    class Sources
      # Which configuration file a run reads, and what a first run does when
      # there is none.
      #
      # The first of {Paths#config_candidates} that exists wins. The two under
      # $HOME outlive any one work directory; the work directory's own
      # `configuration.yml` is the fallback, and the only one a first run
      # seeds.
      class ConfigurationFile
        # @param paths [Paths]
        # @param reporter [Reporter]
        # @param runner [Runner] opens the editor
        # @param input [IO] where a yes or no comes from
        # @param env [Hash{String => String}] read for EDITOR and VISUAL
        def initialize(paths:, reporter:, runner:, input:, env:)
          @paths = paths
          @reporter = reporter
          @runner = runner
          @input = input
          @env = env
          @labels = Labels.new(work: paths.work, home: paths.home)
        end

        # Looked up on every call rather than once: a seed creates the file a
        # moment after the first lookup found nothing.
        #
        # @return [String, nil] the configuration in use, nil when there is none
        def path = paths.config_candidates.find { File.file?(it) }

        # @return [String] the work directory's own file, the one a first run seeds
        def local = paths.config_candidates.last

        # @param file [String] one of the candidates
        # @return [String] `~/…` when under $HOME
        def label(file = path || local) = labels.tilde(file)

        # @return [Configuration] the file in use, read and checked
        # @raise [ConfigError] with the file's name in front of what is wrong with it
        def load
          Configuration.load(path)
        rescue ConfigError => e
          raise ConfigError, "#{label}: #{e.message}"
        end

        # A first run has nothing to read. Seeding the example across is the
        # easy half; the hard half is that a configuration nobody has looked at
        # should not silently become what a machine installs. So the copy
        # always happens and the install only continues if somebody said it
        # should.
        #
        # Without a terminal there is nobody to ask, and guessing "yes" would
        # install a stranger's list of skills unattended. The seed is reported
        # and the run stops, which a second run turns into an ordinary install.
        #
        # @return [Boolean] whether the caller should go on
        # @raise [ConfigError] when there is no configuration and no example to seed one from
        def ready?
          if (file = path)
            # Said only when it is not the work directory's own file: one under
            # $HOME quietly shadows a configuration.yml sitting right there.
            reporter.note("reading #{label(file)}") unless file == local
            return true
          end

          seed
          confirmed?
        end

        private

        # @return [Paths]
        attr_reader :paths

        # @return [Reporter]
        attr_reader :reporter

        # @return [Runner]
        attr_reader :runner

        # @return [IO]
        attr_reader :input

        # @return [Hash{String => String}]
        attr_reader :env

        # @return [Labels]
        attr_reader :labels

        # @return [void]
        # @raise [ConfigError] when there is no example to seed from
        def seed
          example = paths.example_config
          unless File.file?(example)
            raise ConfigError, "no configuration (#{paths.config_candidates.map { label(it) }.join(", ")}), " \
                               "and no #{File.basename(example)} to seed one from"
          end

          FileUtils.mkdir_p(File.dirname(local))
          FileUtils.cp(example, local)
          reporter.ok("seeded #{label(local)} from #{File.basename(example)}")
        end

        # @return [Boolean] whether somebody said to install what was seeded
        def confirmed?
          unless input.tty?
            reporter.note("nobody here to ask, so nothing installed — read it, then run again")
            return false
          end

          reporter.say("  install what it lists, as it stands? [y/N] ")
          return true if %w[y yes].include?(input.gets.to_s.strip.downcase)

          editor = env["EDITOR"] || env["VISUAL"]
          if editor
            reporter.note("opening it in #{editor} — run again when you are happy with it")
            runner.run(*Shellwords.split(editor), local)
          else
            reporter.note("edit #{label(local)} and run again")
          end
          false
        end
      end
    end
  end
end
