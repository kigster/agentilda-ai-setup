# frozen_string_literal: true

require "fileutils"

RSpec.describe Agent::Sync::CLI::Refresh, type: :aruba do
  subject(:command) { last_command_started }

  let(:home) { expand_path("home") }
  let(:agents) { File.join(home, ".agents") }
  let(:work) { expand_path("work") }
  let(:configuration) { "sources: []\n" }

  before do
    FileUtils.mkdir_p(File.join(agents, "config"))
    File.write(File.join(agents, "config", "AGENTS.md"), "# Agents\n")
    if configuration
      FileUtils.mkdir_p(File.join(home, ".local", "config"))
      File.write(File.join(home, ".local", "config", "openlanes-configuration.yml"), configuration)
    end
    { "HOME" => home, "AGENTS_DIR" => agents, "CLAUDE_DIR" => File.join(home, ".claude"), "AGENT_SYNC_ROOT" => work }
      .each { |name, value| set_environment_variable(name, value) }
    run_command_and_stop("agent-sync refresh", fail_on_error: false)
  end

  describe "when the configuration lists no sources" do
    it { is_expected.to have_exit_status(0) }
    it { expect(Dir).to exist(File.join(agents, "skills")) }
    it { expect(File).to be_symlink(File.join(home, ".claude", "CLAUDE.md")) }
  end

  describe "when there is no configuration yet" do
    let(:configuration) { nil }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).to exist(File.join(work, "configuration.yml")) }
    it { expect(File).not_to exist(File.join(home, ".claude", "CLAUDE.md")) }
  end

  describe "when the configuration is invalid" do
    let(:configuration) { "sources:\n  - name: x\n    type: nonsense\n" }

    it { is_expected.to have_exit_status(78) }
  end
end
