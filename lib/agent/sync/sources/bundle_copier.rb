# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Sources
      # Copies plugin bundles into plugins/.
      #
      # A bundle is installed as one copy, not a symlink into staging, which
      # `--force` wipes. Its own `skills/` subdirectory, if it has one, is then
      # fanned out the same way an external skills source is: a plugin's
      # skills are still just skills, reachable without knowing which plugin
      # they came from.
      #
      # `include_skills`/`exclude_skills` govern that fan-out, and
      # `include_plugins`/`exclude_plugins` govern the copy, but neither ever
      # reaches inside a bundle: it stays whole because it is one unit with its
      # own manifest, and half a plugin is not a smaller plugin.
      class BundleCopier
        # @param linker [Linker]
        # @param fanout [SkillFanout]
        # @param reporter [Reporter]
        # @param plugins [String] the plugins/ directory
        # @param dry_run [Boolean]
        def initialize(linker:, fanout:, reporter:, plugins:, dry_run:)
          @linker = linker
          @fanout = fanout
          @reporter = reporter
          @plugins = plugins
          @dry_run = dry_run
        end

        # Every child directory of `dir`, as its own bundle.
        #
        # @param dir [String] a directory of bundles
        # @param source [Source]
        # @return [void]
        def copy_all(dir, source)
          Dir.children(dir).sort.reject { it.start_with?(".") }.each do |name|
            bundle = File.join(dir, name)
            copy(bundle, name, source) if File.directory?(bundle)
          end
        end

        # One bundle, copied whole into `plugins/<name>`, and its own skills
        # fanned out afterwards if this source adopts skills as well.
        #
        # A command source can write several bundles at once, which is why this
        # takes the directory and the name rather than reading both off the
        # source.
        #
        # @param bundle_dir [String] the bundle as it sits in staging
        # @param name [String] what it installs as
        # @param source [Source] whose filter and manifest owner apply
        # @return [void]
        def copy(bundle_dir, name, source)
          unless source.wants?("plugins", name)
            reporter.note("#{source.name}: #{source.filter_summary("plugins")} skipped plugins/#{name}")
            return
          end

          dest = File.join(plugins, name)
          reporter.note("#{source.name}: installing plugin -> plugins/#{name}")
          write(bundle_dir, dest) unless dry_run
          linker.claim(dest, source.name)
          reporter.ok("plugins/#{name}")

          return unless source.adopts?("skills")

          skills_root = File.join(dry_run ? bundle_dir : dest, "skills")
          fanout.link(source, fanout.find(skills_root), label: "plugin") if File.directory?(skills_root)
        end

        private

        # @return [Linker]
        attr_reader :linker

        # @return [SkillFanout]
        attr_reader :fanout

        # @return [Reporter]
        attr_reader :reporter

        # @return [String]
        attr_reader :plugins

        # @return [Boolean]
        attr_reader :dry_run

        # @param bundle_dir [String]
        # @param dest [String]
        # @return [void]
        def write(bundle_dir, dest)
          FileUtils.rm_rf(dest)
          FileUtils.mkdir_p(File.dirname(dest))
          FileUtils.cp_r(bundle_dir, dest)
        end
      end
    end
  end
end
