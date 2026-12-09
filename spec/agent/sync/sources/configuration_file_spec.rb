# frozen_string_literal: true

require_relative "sandbox"

RSpec.describe Agent::Sync::Sources::ConfigurationFile do
  subject(:file) { described_class.new(paths:, reporter:, runner:, input:, env:) }

  include_context "with a sources sandbox"

  let(:env) { {} }
  let(:home_config) { File.join(home, ".local", "config", "openlanes-configuration.yml") }
  let(:dot_config) { File.join(home, ".openlanes-configuration.yml") }
  let(:example) { { "sources" => [{ "name" => "up", "type" => "skills", "repo" => "/nowhere", "path" => "skills" }] } }

  describe "where the configuration is read from" do
    describe "when all three exist" do
      before { [home_config, dot_config, local_config].each { write_yaml(it, {}) } }

      its(:path) { is_expected.to eq(home_config) }
      its(:label) { is_expected.to eq("~/.local/config/openlanes-configuration.yml") }

      it "announces it" do
        file.ready?
        expect(output).to include("reading ~/.local/config/openlanes-configuration.yml")
      end
    end

    describe "when the dot file and the work directory's own exist" do
      before { [dot_config, local_config].each { write_yaml(it, {}) } }

      its(:path) { is_expected.to eq(dot_config) }

      it "announces it" do
        file.ready?
        expect(output).to include("reading ~/.openlanes-configuration.yml")
      end
    end

    describe "when only the work directory's own exists" do
      let(:config) { {} }

      its(:path) { is_expected.to eq(local_config) }
      its(:ready?) { is_expected.to be(true) }

      it "reads it without announcing it" do
        file.ready?
        expect(output).not_to include("reading ")
      end
    end

    describe "when a home configuration exists" do
      before do
        write_yaml(dot_config, {})
        write_yaml(paths.example_config, example)
        file.ready?
      end

      it("seeds nothing") { expect(File.exist?(local_config)).to be(false) }
    end
  end

  # Without a terminal there is nobody to ask: the same shape as cron, CI or
  # an agent harness, and the branch that matters most, because it is the one
  # where nobody is watching.
  describe "a first run with no configuration" do
    before { write_yaml(paths.example_config, example) }

    its(:ready?) { is_expected.to be(false) }
    its(:path) { is_expected.to be_nil }

    describe "after it has run" do
      before { file.ready? }

      it("seeds the work directory's own file") { expect(YAML.safe_load_file(local_config)).to eq(example) }
      it { expect(output).to include("seeded ~/.local/share/agent-sync/configuration.yml from configuration.example.yml") }
      it { expect(output).to include("nobody here to ask") }
    end

    describe "when somebody at a terminal says yes" do
      let(:input) { instance_double(IO, tty?: true, gets: "y\n") }

      its(:ready?) { is_expected.to be(true) }
    end

    describe "when somebody at a terminal says no" do
      let(:input) { instance_double(IO, tty?: true, gets: "\n") }

      before { file.ready? }

      it { expect(output).to include("edit ~/.local/share/agent-sync/configuration.yml and run again") }
    end

    describe "when somebody at a terminal says no, with an editor set" do
      let(:input) { instance_double(IO, tty?: true, gets: "n\n") }
      let(:env) { { "VISUAL" => "true" } }

      before { file.ready? }

      it { expect(output).to include("opening it in true") }
    end

    describe "when there is no example to seed from either" do
      before { FileUtils.rm_f(paths.example_config) }

      it { expect { file.ready? }.to raise_error(Agent::Sync::ConfigError, %r{\Ano configuration \(~/\.local/config}) }
    end
  end

  describe "the next install, now that the file is there" do
    subject(:sources) { Agent::Sync::Sources.new(paths:, reporter:, runner:, input:) }

    let(:example) { { "sources" => [{ "name" => "up", "type" => "skills", "repo" => upstream(%w[alpha]), "path" => "skills" }] } }

    before { write_yaml(paths.example_config, example) }

    it { expect(sources.install).to eq(:seeded) }

    describe "after the seed" do
      before { sources.install }

      it("installed nothing yet") { expect(File.exist?(paths.skills)).to be(false) }

      it "installs" do
        sources.install
        expect(installed_skills).to eq(%w[alpha])
      end
    end
  end

  describe "#load" do
    before { write_yaml(local_config, "sorces" => []) }

    it("names the file in front of what is wrong") { expect { file.load }.to raise_error(Agent::Sync::ConfigError, %r{\A~/\.local/share/agent-sync/configuration\.yml: keys nothing reads at the top level: sorces \(did you mean sources\?\)}) }
  end
end
