# frozen_string_literal: true

require "fileutils"

RSpec.describe Agent::Sync::CLI::Install, type: :aruba do
  subject(:command) { last_command_started }

  let(:home) { expand_path("home") }
  let(:agents) { File.join(home, ".agents") }
  let(:claude) { File.join(home, ".claude") }
  let(:work) { expand_path("work") }
  let(:flags) { "--no-sources --no-gems" }

  before do
    FileUtils.mkdir_p(File.join(work, "skills", "tidy"))
    File.write(File.join(work, "skills", "tidy", "SKILL.md"), "---\nname: tidy\n---\n")
    { "HOME" => home, "AGENTS_DIR" => agents, "CLAUDE_DIR" => claude, "AGENT_SYNC_ROOT" => work }
      .each { |name, value| set_environment_variable(name, value) }
    run_command_and_stop("agent-sync install #{flags}", fail_on_error: false)
  end

  it { is_expected.to have_exit_status(0) }
  it { expect(File).to exist(File.join(agents, "skills", "tidy", "SKILL.md")) }
  it { expect(File).to be_executable(File.join(agents, "bin", "pr-review-labels")) }
  it { expect(File).to be_symlink(File.join(claude, "CLAUDE.md")) }
  it { expect(File).to be_symlink(File.join(home, "AGENTS.md")) }

  describe "when run with --no-setup" do
    let(:flags) { "--no-sources --no-gems --no-setup" }

    it { expect(File).to exist(File.join(agents, "skills", "tidy", "SKILL.md")) }
    it { expect(File).not_to exist(File.join(claude, "CLAUDE.md")) }
  end

  describe "when run with --dry-run" do
    let(:flags) { "--no-sources --dry-run" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).not_to exist(agents) }
    it { is_expected.to have_output(/would install gems/) }
  end

  describe "when only skills are selected" do
    let(:flags) { "--no-sources --no-gems --no-setup --skills" }

    it { is_expected.to have_exit_status(0) }
    it { expect(Dir).to exist(File.join(agents, "skills")) }
    it { expect(File).not_to exist(File.join(agents, "context")) }
  end

  describe "when sources run and no configuration exists yet" do
    let(:flags) { "--no-gems" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).to exist(File.join(work, "configuration.yml")) }
    it { expect(File).not_to exist(agents) }
  end
end
