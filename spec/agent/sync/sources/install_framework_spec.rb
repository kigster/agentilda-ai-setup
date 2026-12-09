# frozen_string_literal: true

require_relative "sandbox"

# A `type: framework` source.
#
# It runs its `install:` the way a command source does, once and inside
# `.sources/<name>`, and then takes nothing: a framework installs itself
# wherever it pleases, so there is nothing for skills/, plugins/ or the
# manifest to record, and nothing to prune.
RSpec.describe Agent::Sync::Sources, "#install" do
  subject(:sources) { described_class.new(paths:, reporter:, runner:, input:) }

  include_context "with a sources sandbox"

  let(:tally) { File.join(tmp, "runs") }
  let(:command) { installer(skills: %w[x], plugins: %w[quota], tally:) }
  let(:source) { { "name" => "fw", "type" => "framework", "install" => command } }
  let(:config) { { "sources" => [source] } }
  let(:runs) { File.read(tally).size }
  let(:staged) { File.join(paths.staging, "fw") }
  let(:owners) { Agent::Sync::Sources::Manifest.load(File.join(paths.staging, "manifest.json")).owners }

  describe "a first install" do
    before { sources.install }

    it("runs the command once") { expect(runs).to eq(1) }
    it("runs it inside staging") { expect(File).to exist(File.join(staged, ".claude", "skills", "x", "SKILL.md")) }
    it("adopts no skill, though it wrote one") { expect(installed_skills).to be_empty }
    it("adopts no bundle, though it wrote one") { expect(installed_plugins).to be_empty }
    it("records nothing in the manifest") { expect(owners).not_to have_key("fw") }
    it { expect(output).to include("fw: installed by its own command; agent-sync adopts nothing from it") }
  end

  describe "a second install" do
    before { 2.times { sources.install } }

    it("leaves the command alone") { expect(runs).to eq(1) }
    it { expect(output).to include("fw: already installed") }
  end

  describe "an install under -f, which is what wipes .sources" do
    before do
      sources.install
      sources.install(force: true)
    end

    it("runs it again") { expect(runs).to eq(2) }
  end

  # A framework that writes nothing into its directory still counts as run,
  # because the directory is the only record a framework leaves here.
  describe "a framework that installs nothing into its own directory" do
    let(:command) { installer(tally:) }

    before { 2.times { sources.install } }

    it("is still run only once") { expect(runs).to eq(1) }
  end

  describe "when the command fails" do
    let(:command) { installer(tally:, fail_with: 3) }

    before { sources.install }

    it { expect(output).to include("exited 3").and include("the registry said no") }
    it("does not report it as adopted") { expect(output).not_to include("adopts nothing from it") }
    it("leaves no directory to read as a finished run") { expect(File).not_to exist(staged) }

    describe "and the next install" do
      before { sources.install }

      it("tries again") { expect(runs).to eq(2) }
    end
  end

  describe "when the command is not on PATH" do
    let(:command) { "definitely-not-a-command --yes" }

    before { sources.install }

    it { expect(output).to include("definitely-not-a-command is not on PATH") }
    it { expect(File).not_to exist(staged) }
  end

  describe "a dry run" do
    before { sources.install(dry_run: true) }

    it("names the command rather than running it") { expect(output).to include("fw: $ #{command}") }
    it { expect(File).not_to exist(tally) }
    it { expect(output).to include("fw: installed by its own command; agent-sync adopts nothing from it") }
  end

  describe "--no-executables" do
    before { sources.install(executables: false) }

    it { expect(output).to include("fw: --no-executables, not running") }
    it { expect(File).not_to exist(tally) }
  end

  describe "when it is for an agent this machine does not have" do
    let(:config) { { "agents" => [{ "name" => "sh" }], "sources" => [source.merge("agents" => ["kiro"])] } }

    before { sources.install }

    it { expect(output).to include("for kiro, none of which this machine has") }
    it("does not run it") { expect(File).not_to exist(tally) }
  end

  # What it used to adopt as a command is now adopted from nobody, so it goes.
  describe "a command source that becomes a framework" do
    before do
      write_yaml(local_config, "sources" => [source.merge("type" => "command")])
      sources.install
      write_yaml(local_config, config)
      sources.install
    end

    it("takes back the skills it adopted as a command") { expect(installed_skills).to be_empty }
    it("takes back the bundles it adopted as a command") { expect(installed_plugins).to be_empty }
    it { expect(owners).not_to have_key("fw") }
  end
end
