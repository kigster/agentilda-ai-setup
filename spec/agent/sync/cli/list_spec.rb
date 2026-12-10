# frozen_string_literal: true

require "fileutils"

RSpec.describe Agent::Sync::CLI::List, type: :aruba do
  subject(:command) { last_command_started }

  let(:home) { expand_path("home") }
  let(:configuration) { "sources:\n  - name: up\n    type: skills\n    repo: https://example.invalid/up\n" }

  before do
    FileUtils.mkdir_p(File.join(home, ".local", "config"))
    File.write(File.join(home, ".local", "config", "openlanes-configuration.yml"), configuration) if configuration
    { "HOME" => home, "AGENT_SYNC_ROOT" => expand_path("work") }.each { |name, value| set_environment_variable(name, value) }
    run_command_and_stop("agent-sync list", fail_on_error: false)
  end

  it { is_expected.to have_exit_status(0) }
  it { expect(command.stdout).to include("Configured sources").and include("[not cloned]") }
  it { expect(command.stdout).to include("nothing installed yet") }

  describe "when no configuration exists yet" do
    let(:configuration) { nil }

    it { is_expected.to have_exit_status(78) }
    it { is_expected.to have_output(/agent-sync config install/) }
    it { expect(File).not_to exist(expand_path("work/configuration.yml")) }
  end
end
