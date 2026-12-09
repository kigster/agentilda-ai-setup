# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # A binary this machine should have, and the vendor's own line for
      # getting it. Two blocks hold these, and they differ only in what the
      # names are used for: `agents:` is also the set a source's `agents:` is
      # matched against, while `executables:` is everything else worth having
      # on PATH and is matched against nothing.
      #
      # `installer` is optional: an entry can be listed purely to say "this
      # machine has one of these", which is all a source's `agents:` needs in
      # order to decide whether its skills have a reader.
      #
      # `exists` is optional too, and is the question "is it already here?"
      # asked the vendor's way. Without it the answer is whether something
      # named `name` is on PATH, which is right for a CLI installed as its own
      # name and wrong for everything else.
      #
      # `update` is the vendor's own way of bringing an entry that is already
      # here up to date. It is never part of a routine run: only `<block>
      # update` asks for it, and only for entries that report themselves
      # installed, because updating something absent is installing it.
      #
      # @!attribute [r] kind
      #   @return [String] "agents" or "executables"
      # @!attribute [r] name
      #   @return [String]
      # @!attribute [r] installer
      #   @return [String, nil] a shell command line
      # @!attribute [r] exists
      #   @return [String, nil] a shell command line, exit 0 meaning installed
      # @!attribute [r] update
      #   @return [String, nil] a shell command line
      Tool = Data.define(:kind, :name, :installer, :exists, :update) do
        # @param kind [String] "agents" or "executables"
        # @param hash [Hash] the raw YAML entry
        # @return [Tool]
        # @raise [ConfigError] when it has no name, an unknown key, or a command that is not a command line
        def self.from_yaml(kind, hash)
          raise ConfigError, "an entry under #{kind}: has no name" if hash["name"].to_s.strip.empty?

          Vocabulary.reject_unknown_keys(hash, Vocabulary::TOOL_KEYS, "#{hash["name"]}: keys nothing reads")

          # Absent is fine; present and not a usable command line is not.
          %w[installer exists update].each do |key|
            value = hash[key]
            next if value.nil? || (value.is_a?(String) && !value.strip.empty?)

            raise ConfigError, "#{hash["name"]}: #{key}: must be a command line, got #{value.inspect}"
          end

          new(kind:, name: hash["name"].to_s, installer: hash["installer"], exists: hash["exists"], update: hash["update"])
        end

        # Looked up on PATH rather than with `which`, so the answer does not
        # depend on a shell being present or on how it was configured.
        #
        # @param search [String] a PATH value
        # @return [String, nil] the executable found, or nil
        def on_path(search)
          search.split(File::PATH_SEPARATOR).each do |dir|
            candidate = File.join(dir, name)
            return candidate if File.file?(candidate) && File.executable?(candidate)
          end
          nil
        end

        # `exists:` goes through a shell, because `command -V foo >/dev/null`
        # is a shell construct. Its output is discarded either way: the exit
        # status is the whole answer, and a probe that printed would bury the
        # run's own report.
        #
        # @param runner [Runner]
        # @return [Boolean]
        def installed?(runner)
          return !on_path(runner.path).nil? unless exists

          runner.shell(exists, quiet: true).success?
        end

        # @param runner [Runner]
        # @return [String] how the run says where it found it
        def evidence(runner) = exists ? "`#{exists}` says yes" : on_path(runner.path).to_s
      end
    end
  end
end
