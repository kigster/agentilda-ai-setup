# frozen_string_literal: true

module Agent
  module Sync
    # Every directory agent-sync reads from or writes to, resolved once and
    # passed down, so nothing below the CLI reads ENV or Dir.home itself.
    #
    # @example
    #   paths = Agent::Sync::Paths.default
    #   paths.skills_source #=> ".../gems/agent-sync-3.0.0/resources/skills"
    #   paths.work          #=> "/Users/you/.local/share/agent-sync"
    Paths = Data.define(:resources, :work, :agents, :claude, :home) do
      # @param env [Hash{String => String}] usually ENV
      # @param home [String] the user's home directory
      # @return [Paths] the defaults, each overridable through env
      def self.default(env: ENV, home: Dir.home)
        new(
          resources: env.fetch("AGENT_SYNC_RESOURCES") { File.expand_path("../../../resources", __dir__) },
          work: env.fetch("AGENT_SYNC_ROOT") { File.join(home, ".local", "share", "agent-sync") },
          agents: env.fetch("AGENTS_DIR") { File.join(home, ".agents") },
          claude: env.fetch("CLAUDE_DIR") { File.join(home, ".claude") },
          home:
        )
      end

      # @return [String] the machine's configuration, which `config install` writes
      def home_config = File.join(home, ".local", "config", "openlanes-configuration.yml")

      # The files a configuration is read from, first one present wins.
      #
      # @return [Array<String>]
      def config_candidates
        [home_config, File.join(home, ".openlanes-configuration.yml"),
         File.join(work, "configuration.yml")]
      end

      # @return [String] the configuration in use, or where `config install` puts one
      def config_file = config_candidates.find { File.file?(it) } || home_config

      # @return [String] the template every configuration starts from
      def example_config = File.join(resources, "configuration.example.yml")

      # @return [String] the JSON schema `config validate` checks against
      def config_schema = File.join(resources, "configuration.schema.json")

      # @return [String] skills authored in this gem
      def skills_source = File.join(resources, "skills")

      # @return [String] where sources are cloned or run
      def staging = File.join(work, ".sources")

      # @return [String] the assembled skills, before the copy into ~/.agents
      def skills = File.join(work, "skills")

      # @return [String] the assembled plugin bundles
      def plugins = File.join(work, "plugins")
    end
  end
end
