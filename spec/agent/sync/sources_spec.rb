# frozen_string_literal: true

require_relative "sources/sandbox"

# The facade's read-mostly verbs. `#install`, `#tools`, `#check` and the
# configuration file each have a spec of their own under sources/.
RSpec.describe Agent::Sync::Sources do
  subject(:sources) { described_class.new(paths:, reporter:, runner:, input:) }

  include_context "with a sources sandbox"

  let(:skills) { %w[alpha beta gamma] }
  let(:repo) { upstream(skills) }
  let(:source) { { "name" => "up", "type" => "skills", "repo" => repo, "path" => "skills" } }
  let(:config) { { "sources" => [source] } }

  describe "#refresh" do
    let(:config) { { "agents" => [{ "name" => "definitely-not-an-agent", "installer" => "echo AGENT-RAN" }], "sources" => [source] } }

    before { sources.refresh }

    it { expect(installed_skills).to eq(%w[alpha beta gamma]) }
    it("runs no installer") { expect(output).not_to include("AGENT-RAN") }
  end

  describe "#list" do
    describe "when a source has filters" do
      let(:skills) { %w[alpha] }
      let(:source) { super().merge("include_skills" => "/.*/", "exclude_skills" => "/\\Aalpha\\z/") }

      it("says both rules, in order") { expect(sources.list).to include("include_skills /.*/, then exclude_skills /\\Aalpha\\z/") }
      it { expect(sources.list).to include("[not cloned]") }
      it { expect(sources.list).to include("nothing installed yet") }
    end

    describe "after an install" do
      before { sources.install }

      it("names the commit") { expect(sources.list).to match(/up\s+skills\s+\S+\s+\[\h{8}\]/) }
      it("counts what each owner holds") { expect(sources.list).to match(/^  up\s+3$/) }
    end

    describe "when a source adopts only part of what it finds" do
      let(:source) { { "name" => "cmd", "type" => "command", "install" => "true", "adopt" => ["skills"] } }

      it { expect(sources.list).to include("adopt skills") }
    end

    describe "when a source is a framework" do
      let(:source) { { "name" => "fw", "type" => "framework", "install" => "true" } }

      it("shows its type and command") { expect(sources.list).to match(/fw\s+framework\s+\$ true\s+\[not run\]/) }
    end

    describe "when a framework has run" do
      let(:source) { { "name" => "fw", "type" => "framework", "install" => "true" } }

      before { sources.install }

      it { expect(sources.list).to include("[installed]") }
      it("owns nothing") { expect(sources.list).to include("nothing installed yet") }
    end

    describe "when nothing is configured" do
      let(:config) { {} }

      it { expect(sources.list).to include("none — add one to ~/.local/share/agent-sync/configuration.yml") }
    end

    describe "when there is no configuration yet" do
      let(:config) { nil }

      before { write_yaml(paths.example_config, "sources" => []) }

      it { expect { sources.list }.to raise_error(Agent::Sync::ConfigError, /no configuration to list/) }

      it "seeds nothing" do
        expect { sources.list }.to raise_error(Agent::Sync::ConfigError)
        expect(File).not_to exist(local_config)
      end
    end
  end
end
