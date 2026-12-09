# frozen_string_literal: true

require "shellwords"

module Agent
  module Sync
    class Sources
      # One entry from configuration.yml's `sources:`, validated.
      #
      # `include_skills` and `exclude_skills` narrow which of the skills a
      # source carries actually reach `skills/`, and the `_plugins` pair does
      # the same for bundles. `agents` and `exclude_agents` say which coding
      # agents a source is for, one or the other. Absent means portable, which
      # is the common case; the vendor-locked source is the exception that has
      # to say so.
      #
      # Where the source sits on disk is not part of it: see {Checkout}.
      #
      # @!attribute [r] name
      #   @return [String]
      # @!attribute [r] type
      #   @return [String] one of {Vocabulary::TYPES}
      # @!attribute [r] repo
      #   @return [String, nil] what to clone; nil for a command or framework source
      # @!attribute [r] path
      #   @return [String, nil] the directory inside the clone it installs from
      # @!attribute [r] install
      #   @return [String, nil] the command line a command or framework source runs
      # @!attribute [r] adopt
      #   @return [Array<String>] which of skills and plugins it hands over
      # @!attribute [r] skill_filters
      #   @return [Array<Array(Symbol, Regexp)>] skill rules, in file order
      # @!attribute [r] plugin_filters
      #   @return [Array<Array(Symbol, Regexp)>] bundle rules, in file order
      # @!attribute [r] agents
      #   @return [Array<String>, nil] the only agents it is for
      # @!attribute [r] exclude_agents
      #   @return [Array<String>, nil] the agents it is not for
      Source = Data.define(:name, :type, :repo, :path, :install, :adopt,
                           :skill_filters, :plugin_filters, :agents, :exclude_agents) do
        # @param hash [Hash] the raw YAML entry
        # @return [Source]
        # @raise [ConfigError] when the entry says something the installer will not guess past
        def self.from_yaml(hash) = SourceParser.parse(hash)

        # Whether anything on this machine would ever read what this source
        # installs.
        #
        # @param known [Array<String>] agents installed, or listed to be
        # @return [Boolean]
        def for_any?(known)
          return agents.intersect?(known) if agents
          return (known - exclude_agents).any? if exclude_agents

          true
        end

        # @return [String, nil] why it was skipped, for the log
        def targeting_note
          return "for #{agents.join(", ")}, none of which this machine has" if agents
          return "excluded from #{exclude_agents.join(", ")}, which is every agent here" if exclude_agents

          nil
        end

        # @return [Boolean] whether it adopts what its command writes
        def command? = type == "command"

        # A framework runs its command exactly as a command source does, then
        # adopts nothing: what it installs lives wherever it put it.
        #
        # @return [Boolean]
        def framework? = type == "framework"

        # @return [Boolean] whether it is fetched by running `install:` rather than by cloning
        def runs? = Vocabulary::RUNNERS.include?(type)

        # @param what [String] "skills" or "plugins"
        # @return [Boolean]
        def adopts?(what) = adopt.include?(what.to_s)

        # Split rather than handed to a shell: a command line pasted out of a
        # README should run as the words it appears to be, without a stray
        # quote or `$HOME` meaning something.
        #
        # @return [Array<String>] the command, split into argv
        def argv = Shellwords.split(install.to_s)

        # Matched against the name the thing would install as, `skills/<name>`
        # or `plugins/<name>`, and not against its path inside the source. A
        # category tree is one source's filing decision; the installed name is
        # the thing you go looking for, so it is the thing you filter on.
        #
        # Every rule is applied in the order the file lists them and the last
        # one to match decides. What nothing matches falls back to the opposite
        # of the first rule: a source that starts by including keeps only what
        # it asked for, and one that starts by excluding keeps everything else.
        #
        # @param kind [String] "skills" or "plugins"
        # @param installed_name [String]
        # @return [Boolean]
        def wants?(kind, installed_name)
          rules = filters_for(kind)
          return true if rules.empty?

          verdict = rules.first.first != :include
          rules.each { |mode, re| verdict = (mode == :include) if re.match?(installed_name) }
          verdict
        end

        # @param kind [String] "skills" or "plugins"
        # @return [Array<Array(Symbol, Regexp)>] that kind's rules, in file order
        def filters_for(kind) = kind.to_s == "plugins" ? plugin_filters : skill_filters

        # @param kind [String] "skills" or "plugins"
        # @return [String, nil] how this source's filter for that kind reads in the output
        def filter_summary(kind = "skills")
          rules = filters_for(kind)
          return nil if rules.empty?

          rules.map { |mode, re| "#{mode}_#{kind} /#{re.source}/" }.join(", then ")
        end

        # @return [Array<String>] every filter this source carries, for the listing
        def filter_summaries = %w[skills plugins].filter_map { filter_summary(it) }

        # @return [String, nil] said only when it is not the default, since
        #   "adopt whatever you find" is what every source without the key does
        def adopt_summary
          return nil if adopt.sort == Vocabulary::ADOPTABLE.sort

          "adopt #{adopt.join(", ")}"
        end
      end
    end
  end
end
