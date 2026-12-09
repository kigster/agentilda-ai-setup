# frozen_string_literal: true

RSpec.describe Agent::Sync::Sources::Source do
  subject(:source) { described_class.from_yaml(entry) }

  let(:entry) { { "name" => "up", "type" => "skills", "repo" => "git@example.com:x.git" } }

  describe "a plain skills source" do
    its(:name) { is_expected.to eq("up") }
    its(:repo) { is_expected.to eq("git@example.com:x.git") }
    its(:adopt) { is_expected.to eq(%w[skills plugins]) }
    its(:adopt_summary) { is_expected.to be_nil }
    its(:filter_summaries) { is_expected.to be_empty }
    its(:targeting_note) { is_expected.to be_nil }
    its(:command?) { is_expected.to be(false) }
    its(:runs?) { is_expected.to be(false) }

    it { is_expected.to be_for_any(%w[claude]) }
    it { is_expected.to be_wants("skills", "anything") }
  end

  describe "a command source" do
    let(:entry) { { "name" => "cmd", "type" => "command", "install" => "npx skills add 'a b' --yes", "adopt" => "skills" } }

    its(:command?) { is_expected.to be(true) }
    its(:repo) { is_expected.to be_nil }
    its(:argv) { is_expected.to eq(["npx", "skills", "add", "a b", "--yes"]) }
    its(:adopt) { is_expected.to eq(%w[skills]) }
    its(:adopt_summary) { is_expected.to eq("adopt skills") }
  end

  describe "a framework source" do
    let(:entry) { { "name" => "fw", "type" => "framework", "install" => "git clone --depth 1 https://example.com/fw fw" } }

    its(:framework?) { is_expected.to be(true) }
    its(:command?) { is_expected.to be(false) }
    its(:runs?) { is_expected.to be(true) }
    its(:repo) { is_expected.to be_nil }
    its(:argv) { is_expected.to eq(%w[git clone --depth 1 https://example.com/fw fw]) }
  end

  describe "filters" do
    let(:entry) { super().merge("exclude_skills" => "/.*/", "include_skills" => "/\\Abeta\\z/") }

    its(:filter_summaries) { is_expected.to eq(["exclude_skills /.*/, then include_skills /\\Abeta\\z/"]) }

    it("lets the last matching rule decide") { is_expected.to be_wants("skills", "beta") }
    it { is_expected.not_to be_wants("skills", "alpha") }
  end

  describe "a lone include" do
    let(:entry) { super().merge("include_skills" => "alpha") }

    it("keeps only what it asked for") { is_expected.not_to be_wants("skills", "gamma") }
    it("takes a bare pattern") { is_expected.to be_wants("skills", "xalphax") }
  end

  describe "agents:" do
    let(:entry) { super().merge("agents" => [" claude "]) }

    its(:agents) { is_expected.to eq(%w[claude]) }
    its(:targeting_note) { is_expected.to eq("for claude, none of which this machine has") }

    it { is_expected.to be_for_any(%w[claude codex]) }
    it { is_expected.not_to be_for_any(%w[codex]) }
  end

  describe "exclude_agents:" do
    let(:entry) { super().merge("exclude_agents" => %w[codex]) }

    it { is_expected.to be_for_any(%w[claude codex]) }
    it { is_expected.not_to be_for_any(%w[codex]) }
  end

  # Every one of these is a typo whose quiet outcome looks enough like success
  # to go unnoticed, so the run stops instead of degrading.
  {
    "a misspelled key" => [{ "include_skils" => "/x/" }, "include_skils (did you mean include_skills?)"],
    "a type nothing implements" => [{ "type" => "wat" }, 'type: "wat" — expected skills, plugin, plugins, command'],
    "a filter with no pattern" => [{ "include_skills" => nil }, "include_skills has no pattern"],
    "a filter that is not a string" => [{ "include_skills" => 3 }, "include_skills must be a string"],
    "a pattern that does not compile" => [{ "include_skills" => "/a(/" }, "is not a valid regular expression"],
    "a plugin filter on a skills source" => [{ "include_plugins" => "/x/" }, "installs no plugin bundles"],
    "install: on a source that clones" => [{ "install" => "true" }, "only runs on a type: command or framework source"],
    "adopt: on a skills source" => [{ "adopt" => ["plugins"] }, "means nothing on a type: skills source"],
    "both agents and exclude_agents" => [{ "agents" => ["claude"], "exclude_agents" => ["codex"] }, "agents and exclude_agents are both set"],
    "agents as a string" => [{ "agents" => "claude" }, "must be a list of names"],
    "an agent that is not a name" => [{ "agents" => [3] }, "must be a list of names, got 3"],
    "an agent that is blank" => [{ "agents" => [" "] }, "has an empty name in it"],
    "an empty agents list" => [{ "agents" => [] }, "leave it out to mean every agent"],
    "a command with nothing to run" => [{ "type" => "command", "repo" => nil }, "needs an `install:`"],
    "a command that names a repo" => [{ "type" => "command", "install" => "true" }, "would be ignored"],
    "a command whose install: is not a string" => [{ "type" => "command", "repo" => nil, "install" => %w[a b] }, "install: must be a command line"],
    "an adopt: nothing recognises" => [{ "type" => "command", "repo" => nil, "install" => "t", "adopt" => ["commands"] }, "expected skills or plugins"],
    "an empty adopt:" => [{ "type" => "command", "repo" => nil, "install" => "t", "adopt" => [] }, "adopt: is empty"],
    "a plugin filter with no pattern" => [{ "type" => "command", "repo" => nil, "install" => "t", "include_plugins" => nil }, "include_plugins has no pattern"],
    "a framework with nothing to run" => [{ "type" => "framework", "repo" => nil }, "type: framework needs an `install:`"],
    "a framework that names a repo" => [{ "type" => "framework", "install" => "t" }, "a type: framework source is fetched by `install:`"],
    "a framework with filters and a path" => [{ "type" => "framework", "repo" => nil, "install" => "t", "path" => "x", "include_skills" => "/x/" },
                                              "adopts nothing, so path, include_skills would be ignored"],
    "a framework with adopt:" => [{ "type" => "framework", "repo" => nil, "install" => "t", "adopt" => ["skills"] }, "adopts nothing, so adopt would be ignored"]
  }.each do |label, (over, saying)|
    describe "with #{label}" do
      let(:entry) { super().merge(over).reject { |key, value| key == "repo" && value.nil? } }

      it { expect { source }.to raise_error(Agent::Sync::ConfigError, Regexp.new(Regexp.escape(saying))) }
    end
  end
end
