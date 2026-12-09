# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Sources
      # One run's claims on skills/ and plugins/: what it installed, under
      # which owner, and from where. Every link and every bundle copy is
      # claimed here before anything is written, so a dry run previews the
      # same prune a real one would perform.
      class Linker
        # @param manifest [Manifest] the record this run writes
        # @param reporter [Reporter]
        # @param labels [Labels]
        # @param dry_run [Boolean]
        # @param force [Boolean] reclaim a path this installer did not put there
        def initialize(manifest:, reporter:, labels:, dry_run:, force:)
          @manifest = manifest
          @reporter = reporter
          @labels = labels
          @dry_run = dry_run
          @force = force
          @installed = {}
          @claimed = {}
        end

        # @return [Manifest]
        attr_reader :manifest

        # Links `source` at `dest` for `owner`, unless something else is in
        # the way.
        #
        # @param source [String] absolute path to link to
        # @param dest [String] absolute path of the link
        # @param owner [String] manifest key that may claim this path
        # @return [String, nil] dest when it is (or under a dry run would be) linked
        def link(source, dest, owner:)
          unless claimable?(dest, owner)
            reporter.warn("#{File.basename(dest)} already exists and was not put there by agent-sync — left alone (pass -f to reclaim it)")
            return nil
          end
          return nil if clash?(source, dest, owner)

          claimed[dest] = { owner:, source: }
          installed[dest] = owner
          write_link(source, dest, owner) unless dry_run
          dest
        end

        # Claims a bundle copy, which is made by the caller rather than here.
        #
        # @param dest [String]
        # @param owner [String]
        # @return [void]
        def claim(dest, owner)
          installed[dest] = owner
          manifest.record(dest, owner) unless dry_run
        end

        # @param dest [String]
        # @return [Boolean] whether this run installed it
        def installed?(dest) = installed.key?(dest)

        private

        # @return [Reporter]
        attr_reader :reporter

        # @return [Labels]
        attr_reader :labels

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :force

        # @return [Hash{String => String}] dest => owner, this run
        attr_reader :installed

        # The same dest, and what it was pointed at, so that two things trying
        # to install under one name can be told apart from one thing installed
        # twice.
        #
        # @return [Hash{String => Hash}]
        attr_reader :claimed

        # Refuse to let an install step land on something it does not own. A
        # skill folder is either a symlink this installer made, or it is
        # somebody else's, and silently replacing one is exactly the kind of
        # "which agent wrote over what" failure this tool goes out of its way
        # to avoid.
        #
        # `--force` is the one override: a real, untracked directory sitting
        # where a source wants to install *is* the staleness that flag exists
        # to clear.
        #
        # @param dest [String]
        # @param owner [String]
        # @return [Boolean]
        def claimable?(dest, owner)
          return true unless File.exist?(dest)
          return true if File.symlink?(dest) && manifest.owner(dest) == owner

          force
        end

        # Two different things installing under one name is not something to
        # pick a winner for. Left alone, the second overwrites the first and
        # the run reports both as installed. Name the clash and keep the first.
        #
        # This is what a repository filing its skills as `<thing>/skills/SKILL.md`
        # rather than `<thing>/skills/<name>/SKILL.md` does to a fan-out: every
        # one of them wants to be called `skills`.
        #
        # @param source [String]
        # @param dest [String]
        # @param owner [String]
        # @return [Boolean] whether it clashed, and was reported
        def clash?(source, dest, owner)
          prior = claimed[dest]
          return false if prior.nil? || prior[:source] == source

          who = prior[:owner] == owner ? owner : "#{owner} and #{prior[:owner]}"
          reporter.bad("#{File.basename(dest)}: #{who} would install both #{labels.short(prior[:source])} and #{labels.short(source)} here — kept the first")
          true
        end

        # @param source [String]
        # @param dest [String]
        # @param owner [String]
        # @return [void]
        def write_link(source, dest, owner)
          already_right = File.symlink?(dest) && File.readlink(dest) == source
          unless already_right
            FileUtils.rm_rf(dest) if File.exist?(dest) || File.symlink?(dest)
            FileUtils.mkdir_p(File.dirname(dest))
            FileUtils.ln_s(source, dest)
          end
          manifest.record(dest, owner)
        end
      end
    end
  end
end
