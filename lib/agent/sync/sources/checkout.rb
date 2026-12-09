# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # One source as it sits in the staging directory: where it is cloned to,
      # or where its command runs, and where inside that its skills and
      # bundles are.
      #
      # @!attribute [r] source
      #   @return [Source]
      # @!attribute [r] staging
      #   @return [String] the staging directory every source lives under
      Checkout = Data.define(:source, :staging) do
        # @return [String] where this source is cloned to, or runs its command in
        def dir = File.join(staging, source.name)

        # @return [Boolean] whether a clone is already there
        def repo? = File.directory?(File.join(dir, ".git"))

        # @return [String] the directory inside the clone this source actually installs from
        def content_dir
          return File.join(dir, source.path) if source.path
          return dir unless source.command?

          # Whichever root the command actually wrote to. The first is the
          # fallback when it wrote neither, so a message about what is missing
          # names something.
          candidates = Vocabulary::COMMAND_ROOTS.map { File.join(dir, it) }
          candidates.find { File.directory?(it) } || candidates.first
        end

        # @return [Boolean] whether there is anything to install from
        def content? = File.directory?(content_dir)

        # Whether the source's command has already run, and so is not run
        # again until `-f` wipes staging.
        #
        # A command source has run once it has left something to adopt. A
        # framework may leave nothing in its directory at all, installing
        # elsewhere, so its directory existing is the only record there is; the
        # fetcher removes that directory when the command fails, which keeps a
        # failure from reading as done.
        #
        # @return [Boolean]
        def ran?
          return File.directory?(dir) if source.framework?

          content? && !Dir.empty?(content_dir)
        end

        # @return [String] where this source's loose skills are
        def skills_root = source.command? ? File.join(content_dir, "skills") : content_dir

        # @return [String] where this source's plugin bundles are
        def plugins_root = File.join(content_dir, "plugins")
      end
    end
  end
end
