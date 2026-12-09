# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # Turns one raw `sources:` entry into a {Source}, refusing anything the
      # installer will not guess its way past. Every refusal here is a typo
      # whose quiet outcome, nothing installed or everything installed, looks
      # enough like success to go unnoticed, so it stops the run instead.
      module SourceParser
        module_function

        # @param hash [Hash] the raw YAML entry
        # @return [Source]
        # @raise [ConfigError]
        def parse(hash)
          name = hash.fetch("name")
          Vocabulary.reject_unknown_keys(hash, Vocabulary::SOURCE_KEYS, "#{name}: keys nothing reads")
          type = hash.fetch("type")
          raise ConfigError, "#{name}: type: #{type.inspect} — expected #{Vocabulary::TYPES.join(", ")}" unless Vocabulary::TYPES.include?(type)

          refuse_adoption_keys(hash, name) if type == "framework"
          plugins = rules(hash, name, "plugins")
          if plugins.any? && !Vocabulary::ADOPTERS.include?(type)
            raise ConfigError, "#{name}: include_plugins and exclude_plugins mean nothing on a type: #{type} source, " \
                               "which installs no plugin bundles"
          end

          targeting = targeting(hash, name)
          Source.new(name:, type:, repo: origin(hash, name, type), path: hash["path"],
                     install: command_for(hash, name, type), adopt: adoption(hash["adopt"], name, type),
                     skill_filters: rules(hash, name, "skills"), plugin_filters: plugins,
                     agents: targeting[:include], exclude_agents: targeting[:exclude])
        end

        # The `include_<kind>`/`exclude_<kind>` rules for one kind, compiled, in
        # the order the file lists them.
        #
        # A source may set both, and then order is the whole meaning:
        #
        #   include_plugins: /.*/
        #   exclude_plugins: /\Aruby-lsp\z/
        #
        # takes everything except ruby-lsp, and swapping the two lines takes
        # only ruby-lsp. YAML preserves the order its keys are written in, which
        # is why this reads them off the entry rather than asking for each by
        # name.
        #
        # @param hash [Hash] the raw YAML entry
        # @param name [String]
        # @param kind [String] "skills" or "plugins"
        # @return [Array<Array(Symbol, Regexp)>] `[:include, /re/]` pairs, in file order
        # @raise [ConfigError] when a key has no pattern
        def rules(hash, name, kind)
          keys = %w[include exclude].map { "#{it}_#{kind}" }

          hash.keys.map(&:to_s).select { keys.include?(it) }.map do |key|
            re = Pattern.compile(hash[key], name, key)
            raise ConfigError, "#{name}: #{key} has no pattern — give it one, or drop the key" if re.nil?

            [key.start_with?("include") ? :include : :exclude, re]
          end
        end

        # `agents:` and `exclude_agents:` as lists of names. A list rather than
        # a pattern because these are names from a fixed, short, declared set,
        # and a typo in one should be caught by the run that reads it rather
        # than quietly matching nothing.
        #
        # @param hash [Hash] the raw YAML entry
        # @param name [String]
        # @return [Hash{Symbol => Array<String>, nil}]
        # @raise [ConfigError] when both are set
        def targeting(hash, name)
          include_list = names(hash["agents"], name, "agents")
          exclude_list = names(hash["exclude_agents"], name, "exclude_agents")
          raise ConfigError, "#{name}: agents and exclude_agents are both set; a source may use one or the other" if include_list && exclude_list

          { include: include_list, exclude: exclude_list }
        end

        # @param value [Object, nil] the raw YAML value
        # @param name [String]
        # @param key [String]
        # @return [Array<String>, nil]
        # @raise [ConfigError] when it is not a non-empty list of names
        def names(value, name, key)
          return nil if value.nil?
          raise ConfigError, "#{name}: #{key} must be a list of names, got #{value.inspect}" unless value.is_a?(Array)
          raise ConfigError, "#{name}: #{key} is empty — leave it out to mean every agent" if value.empty?

          value.map do |entry|
            raise ConfigError, "#{name}: #{key} must be a list of names, got #{entry.inspect}" unless entry.is_a?(String)
            raise ConfigError, "#{name}: #{key} has an empty name in it" if entry.strip.empty?

            entry.strip
          end
        end

        # A framework installs wherever it pleases and agent-sync adopts nothing
        # from it, so every key that narrows what a source hands over would be
        # read by nobody. Refused by presence, a bare `path:` included, because
        # the schema refuses by presence too and the two must agree.
        #
        # @param hash [Hash] the raw YAML entry
        # @param name [String]
        # @return [void]
        # @raise [ConfigError] when the entry carries any of {Vocabulary::ADOPTION_KEYS}
        def refuse_adoption_keys(hash, name)
          present = hash.keys.map(&:to_s) & Vocabulary::ADOPTION_KEYS
          return if present.empty?

          raise ConfigError, "#{name}: a type: framework source adopts nothing, so #{present.join(", ")} would be ignored"
        end

        # A source is fetched by cloning a repository or by running a command,
        # and never by both. Naming the wrong one for the type is a typo whose
        # quiet outcome is a key nobody reads, so it stops the run.
        #
        # @param hash [Hash]
        # @param name [String]
        # @param type [String]
        # @return [String, nil]
        # @raise [ConfigError]
        def origin(hash, name, type)
          return hash.fetch("repo") unless Vocabulary::RUNNERS.include?(type)
          raise ConfigError, "#{name}: a type: #{type} source is fetched by `install:`, so `repo:` would be ignored" if hash["repo"]

          nil
        end

        # The command line a command or framework source runs. Both need one,
        # and a source that clones has no use for one.
        #
        # @param hash [Hash]
        # @param name [String]
        # @param type [String]
        # @return [String, nil] nil for a source that clones
        # @raise [ConfigError] when a runner has none, or a cloner names one
        def command_for(hash, name, type)
          value = hash["install"]
          unless Vocabulary::RUNNERS.include?(type)
            raise ConfigError, "#{name}: `install:` only runs on a type: command or framework source, and this is type: #{type}" if value

            return nil
          end
          raise ConfigError, "#{name}: type: #{type} needs an `install:` command to run" if value.to_s.strip.empty?
          raise ConfigError, "#{name}: install: must be a command line, got #{value.inspect}" unless value.is_a?(String)

          value
        end

        # What a source is allowed to contribute. One command can write both a
        # plugin bundle and loose skills, and wanting only one half of that is
        # a normal thing to want, so it is a list rather than a type.
        #
        # @param value [String, Array<String>, nil]
        # @param name [String]
        # @param type [String]
        # @return [Array<String>]
        # @raise [ConfigError]
        def adoption(value, name, type)
          return Vocabulary::ADOPTABLE.dup if value.nil?
          raise ConfigError, "#{name}: `adopt:` means nothing on a type: #{type} source, which only ever installs skills" unless Vocabulary::ADOPTERS.include?(type)

          list = Array(value).map(&:to_s)
          unknown = list - Vocabulary::ADOPTABLE
          raise ConfigError, "#{name}: adopt: #{unknown.join(", ")} — expected #{Vocabulary::ADOPTABLE.join(" or ")}" unless unknown.empty?
          raise ConfigError, "#{name}: adopt: is empty — delete the source instead of asking it for nothing" if list.empty?

          list
        end
      end
    end
  end
end
