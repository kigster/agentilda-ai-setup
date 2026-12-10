# frozen_string_literal: true

require "fileutils"

RSpec.describe Agent::Sync::CLI::Tools, type: :aruba do
  subject(:command) { last_command_started }

  let(:home) { expand_path("home") }
  let(:marker) { File.join(home, "fake-agent") }
  let(:configuration) do
    <<~YAML
      agents:
        - name: fake-agent
          installer: touch "#{marker}"
          exists: test -f "#{marker}"
          update: touch "#{marker}-updated"
      executables:
        - name: fake-tool
          installer: touch "#{home}/fake-tool"
          exists: test -f "#{home}/fake-tool"
      sources: []
    YAML
  end
  let(:arguments) { "agents" }

  before do
    FileUtils.mkdir_p(File.join(home, ".local", "config"))
    File.write(File.join(home, ".local", "config", "openlanes-configuration.yml"), configuration) if configuration
    { "HOME" => home, "AGENT_SYNC_ROOT" => expand_path("work") }.each { |name, value| set_environment_variable(name, value) }
    run_command_and_stop("agent-sync #{arguments}", fail_on_error: false)
  end

  describe "agents, with no verb" do
    it { is_expected.to have_exit_status(0) }
    it { is_expected.to have_output(/fake-agent not installed/) }
    it { expect(File).not_to exist(marker) }
  end

  describe "agents install" do
    let(:arguments) { "agents install" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).to exist(marker) }
  end

  describe "agents install --dry-run" do
    let(:arguments) { "agents install -n" }

    it { is_expected.to have_output(/fake-agent would run/) }
    it { expect(File).not_to exist(marker) }
  end

  describe "agents update" do
    let(:arguments) { "agents update" }

    describe "when the agent is not installed" do
      it { is_expected.to have_output(/agent-sync agents install fake-agent` first/) }
      it { expect(File).not_to exist("#{marker}-updated") }
    end

    describe "when the agent is installed" do
      let(:configuration) { super().sub(%(exists: test -f "#{marker}"), "exists: \"true\"") }

      it { is_expected.to have_exit_status(0) }
      it { expect(File).to exist("#{marker}-updated") }
    end
  end

  describe "agents install --reinstall, when the agent is already here" do
    let(:arguments) { "agents install --reinstall" }
    let(:configuration) { super().sub(%(exists: test -f "#{marker}"), "exists: \"true\"") }

    it { is_expected.to have_output(/fake-agent \(reinstalling\)/) }
    it { expect(File).to exist(marker) }
  end

  describe "executables install NAME" do
    let(:arguments) { "executables install fake-tool" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).to exist(File.join(home, "fake-tool")) }
    it { expect(File).not_to exist(marker) }
  end

  describe "agents install, when the installer fails" do
    let(:arguments) { "agents install" }
    let(:configuration) { super().sub(%(installer: touch "#{marker}"), "installer: exit 3") }

    it { is_expected.to have_exit_status(1) }
    it { is_expected.to have_output(/agents: fake-agent failed/) }
  end

  describe "with no configuration" do
    let(:configuration) { nil }
    let(:arguments) { "agents install -n" }

    it { is_expected.to have_exit_status(78) }
    it { expect(File).not_to exist(expand_path("work/configuration.yml")) }
  end

  describe "a name the block does not list" do
    let(:arguments) { "agents install nope" }

    it { is_expected.to have_exit_status(78) }
    it { is_expected.to have_output(/not listed under agents: nope/) }
  end

  describe "an unknown verb" do
    let(:arguments) { "agents frob" }

    it { is_expected.to have_exit_status(64) }
    it { is_expected.to have_output(/unknown verb "frob", expected list, install, update/) }
  end

  describe "the abstract base" do
    subject(:command) { described_class.new }

    it { expect { command.send(:kind) }.to raise_error(NotImplementedError, /must name its block/) }
  end
end
