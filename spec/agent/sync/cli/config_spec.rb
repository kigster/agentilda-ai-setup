# frozen_string_literal: true

require "fileutils"

RSpec.describe Agent::Sync::CLI::Config, type: :aruba do
  subject(:command) { last_command_started }

  let(:home) { expand_path("home") }
  let(:target) { File.join(home, ".local", "config", "openlanes-configuration.yml") }
  let(:example) { File.read(Agent::Sync::Paths.default(home:).example_config) }
  let(:schema) { File.join(File.dirname(target), "configuration.schema.json") }

  before do
    FileUtils.mkdir_p(home)
    set_environment_variable("HOME", home)
    set_environment_variable("AGENT_SYNC_ROOT", expand_path("work"))
  end

  describe "install" do
    before { run_command_and_stop("agent-sync config install #{flags}", fail_on_error: false) }

    let(:flags) { "" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File.read(target)).to eq(example) }
    it { expect(File.read(schema)).to eq(File.read(Agent::Sync::Paths.default(home:).config_schema)) }

    describe "when run with --dry-run" do
      let(:flags) { "--dry-run" }

      it { is_expected.to have_output(/would copy configuration.schema.json/) }
      it { expect(File).not_to exist(target) }
      it { expect(File).not_to exist(schema) }
    end
  end

  describe "install over an existing configuration" do
    before do
      FileUtils.mkdir_p(File.dirname(target))
      File.write(target, "agents: []\n")
      run_command_and_stop("agent-sync config install #{flags}", fail_on_error: false)
    end

    let(:flags) { "" }

    it { is_expected.to have_output(/already in place/) }
    it { expect(File.read(target)).to eq("agents: []\n") }
    it("still refreshes the schema") { expect(File).to exist(schema) }

    describe "when run with --overwrite" do
      let(:flags) { "--overwrite" }

      it { is_expected.to have_output(/backed up/) }
      it { expect(File.read(target)).to eq(example) }
    end
  end

  describe "validate" do
    before { run_command_and_stop("agent-sync config validate #{file}", fail_on_error: false) }

    let(:file) { expand_path("candidate.yml") }

    describe "when the file matches the schema" do
      let(:file) { expand_path("candidate.yml").tap { File.write(it, "sources: []\n") } }

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(/is valid/) }
    end

    describe "when the file breaks the schema" do
      let(:file) { expand_path("candidate.yml").tap { File.write(it, "sources:\n  - name: x\n    type: nonsense\n") } }

      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(%r{/sources/0/type}) }
    end

    describe "when the file is missing" do
      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/no configuration at/) }
    end

    describe "when the file is not YAML" do
      let(:file) { expand_path("candidate.yml").tap { File.write(it, "sources: [\n") } }

      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/not valid YAML/) }
    end
  end

  describe "edit" do
    before do
      if existing
        FileUtils.mkdir_p(File.dirname(target))
        File.write(target, existing)
      end
      set_environment_variable("EDITOR", editor)
      run_command_and_stop("agent-sync config edit", fail_on_error: false)
    end

    let(:existing) { nil }
    let(:editor) { "true" }

    describe "when there is no configuration yet" do
      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/config install/) }
    end

    describe "when the edit leaves a valid file" do
      let(:existing) { "agents: []\n" }
      let(:editor) { "sh -c 'echo \"sources: []\" > \"$0\"'" }

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(/is valid/) }
    end

    describe "when the edit breaks the schema" do
      let(:existing) { "agents: []\n" }
      let(:editor) { "sh -c 'echo \"bogus: 1\" > \"$0\"'" }

      it { is_expected.to have_exit_status(78) }
    end

    describe "when the editor fails" do
      let(:existing) { "agents: []\n" }
      let(:editor) { "false" }

      it { is_expected.to have_exit_status(1) }
      it { is_expected.to have_output(/editor exited/) }
    end
  end
end
