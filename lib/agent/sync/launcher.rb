# frozen_string_literal: true

module Agent
  module Sync
    # Starts the CLI. The executables and the Aruba suite both build one, each
    # with its own argv and streams, and it exits only through kernel.exit.
    class Launcher
      # @param argv [Array<String>]
      # @param stdin [IO]
      # @param stdout [IO]
      # @param stderr [IO]
      # @param kernel [#exit]
      def initialize(argv, stdin = $stdin, stdout = $stdout, stderr = $stderr, kernel = Kernel)
        @argv = argv
        @stdin = stdin
        @stdout = stdout
        @stderr = stderr
        @kernel = kernel
      end

      # Runs the command and exits with its status.
      #
      # @return [void]
      def execute!
        kernel.exit(run)
      end

      private

      # @return [Array<String>]
      attr_reader :argv

      # @return [IO]
      attr_reader :stdin

      # @return [IO]
      attr_reader :stdout

      # @return [IO]
      attr_reader :stderr

      # @return [#exit]
      attr_reader :kernel

      # dry-cli exits by itself after help or a usage error; its status is kept.
      #
      # @return [Integer] the exit status
      def run
        with_stdin { Dry::CLI.new(CLI).call(arguments: argv, out: stdout, err: stderr) }
        0
      rescue SystemExit => e
        e.status
      rescue Error => e
        stderr.puts("agent-sync: #{e.message}")
        e.exit_code
      rescue Interrupt
        130
      rescue StandardError => e
        stderr.puts("agent-sync: #{e.message}")
        stderr.puts(e.backtrace) if argv.intersect?(%w[-v --verbose])
        1
      end

      # dry-cli hands a command its out and err streams but no input, so a
      # command that asks a question reads $stdin. Pointing $stdin at this
      # run's input is what keeps an in-process spec from waiting on the
      # terminal it was started from.
      #
      # @yield the command
      # @return [Object] what the block returns
      def with_stdin
        original = $stdin
        $stdin = stdin
        yield
      ensure
        $stdin = original
      end
    end
  end
end
