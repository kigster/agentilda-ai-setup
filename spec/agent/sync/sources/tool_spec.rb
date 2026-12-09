# frozen_string_literal: true

RSpec.describe Agent::Sync::Sources::Tool do
  subject(:tool) { described_class.from_yaml("agents", entry) }

  let(:entry) { { "name" => "sh" } }
  let(:runner) { Agent::Sync::Sources::Runner.new }

  its(:kind) { is_expected.to eq("agents") }
  its(:name) { is_expected.to eq("sh") }
  its(:installer) { is_expected.to be_nil }

  it { is_expected.to be_installed(runner) }
  it { expect(tool.evidence(runner)).to end_with("/sh") }

  describe "when it is nowhere on PATH" do
    let(:entry) { { "name" => "definitely-not-an-agent" } }

    it { is_expected.not_to be_installed(runner) }
  end

  describe "with exists:" do
    let(:entry) { { "name" => "definitely-not-an-agent", "exists" => "true" } }

    it { is_expected.to be_installed(runner) }
    it { expect(tool.evidence(runner)).to eq("`true` says yes") }
  end

  describe "with a failing exists:" do
    let(:entry) { { "name" => "sh", "exists" => "false" } }

    it { is_expected.not_to be_installed(runner) }
  end

  {
    "no name" => [{ "name" => " " }, "an entry under agents: has no name"],
    "a misspelled key" => [{ "instaler" => "x" }, "instaler (did you mean installer?)"],
    "an installer that is not a string" => [{ "installer" => 42 }, "installer: must be a command line, got 42"],
    "a blank update" => [{ "update" => "  " }, "update: must be a command line"]
  }.each do |label, (over, saying)|
    describe "with #{label}" do
      let(:entry) { super().merge(over) }

      it { expect { tool }.to raise_error(Agent::Sync::ConfigError, Regexp.new(Regexp.escape(saying))) }
    end
  end
end
