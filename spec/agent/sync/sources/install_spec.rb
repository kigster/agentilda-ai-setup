# frozen_string_literal: true

require "json"
require_relative "sandbox"

# The installer run in-process against throwaway git repositories, a
# throwaway home and a throwaway work directory: skills, plugin and plugins
# sources. Command sources are in install_command_spec.rb.
RSpec.describe Agent::Sync::Sources, "#install" do
  subject(:sources) { described_class.new(paths:, reporter:, runner:, input:) }

  include_context "with a sources sandbox"

  let(:skills) { %w[alpha beta gamma] }
  let(:repo) { upstream(skills) }
  let(:source) { { "name" => "up", "type" => "skills", "repo" => repo, "path" => "skills" } }
  let(:config) { { "sources" => [source] } }

  describe "with no filter" do
    before { sources.install }

    it { expect(installed_skills).to eq(%w[alpha beta gamma]) }
    it { expect(File.symlink?(File.join(paths.skills, "alpha"))).to be(true) }
  end

  it { expect(sources.install).to eq(:installed) }

  describe "include_skills" do
    before { sources.install }

    describe "when it names some of them" do
      let(:source) { super().merge("include_skills" => "/\\A(alpha|gamma)\\z/") }

      it { expect(installed_skills).to eq(%w[alpha gamma]) }
    end

    describe "when it is written with flags" do
      let(:skills) { %w[Alpha beta] }
      let(:source) { super().merge("include_skills" => "/alpha/i") }

      it { expect(installed_skills).to eq(%w[Alpha]) }
    end

    describe "when the skills sit under a category" do
      let(:skills) { %w[engineering/alpha deprecated/beta] }
      let(:source) { super().merge("include_skills" => "/\\Aalpha\\z/") }

      it("matches the installed name, not the path inside the source") { expect(installed_skills).to eq(%w[alpha]) }
    end
  end

  describe "exclude_skills" do
    let(:source) { super().merge("exclude_skills" => "/\\Abeta\\z/") }

    before { sources.install }

    it { expect(installed_skills).to eq(%w[alpha gamma]) }
    it { expect(output).to include("exclude_skills /\\Abeta\\z/ skipped 1 of 3: beta") }
  end

  # Both filters at once, which is how you say "all of it except that one".
  # Order is the meaning: the rules apply top to bottom and the last one to
  # match a name decides.
  describe "both filters on one source" do
    before { sources.install }

    describe "when include is written first" do
      let(:source) { super().merge("include_skills" => "/.*/", "exclude_skills" => "/\\Abeta\\z/") }

      it { expect(installed_skills).to eq(%w[alpha gamma]) }
    end

    describe "when exclude is written first" do
      let(:source) { super().merge("exclude_skills" => "/.*/", "include_skills" => "/\\Abeta\\z/") }

      it { expect(installed_skills).to eq(%w[beta]) }
    end
  end

  describe "a plugin source" do
    let(:skills) { %w[alpha beta] }
    let(:source) { { "name" => "up", "type" => "plugin", "repo" => repo, "include_skills" => "/\\Aalpha\\z/" } }

    before { sources.install }

    it("filters the fan-out into skills/") { expect(installed_skills).to eq(%w[alpha]) }
    it("keeps the bundle whole") { expect(children(File.join(paths.plugins, "up", "skills"))).to eq(%w[alpha beta]) }
  end

  describe "a plugin source whose bundle a filter excludes" do
    let(:repo) { upstream(%w[alpha], under: "pstack/skills") }
    let(:source) { { "name" => "pstack", "type" => "plugin", "repo" => repo, "path" => "pstack", "exclude_plugins" => "/\\Apstack\\z/" } }

    before { sources.install }

    it { expect(installed_plugins).to be_empty }
    it { expect(installed_skills).to be_empty }
  end

  # A marketplace repository is a directory of bundles rather than one
  # bundle: one entry and one clone instead of one of each per bundle.
  describe "type: plugins" do
    let(:bundles) { %w[quota ledger] }
    let(:source) { { "name" => "market", "type" => "plugins", "repo" => marketplace(bundles), "path" => "plugins" } }

    before { sources.install }

    it { expect(installed_plugins).to eq(%w[ledger quota]) }
    it { expect(installed_skills).to eq(%w[ledger-skill quota-skill]) }

    describe "when the filters narrow it, in the order written" do
      let(:bundles) { %w[quota ledger tax] }
      let(:source) { super().merge("include_plugins" => "/.*/", "exclude_plugins" => "/\\Aledger\\z/") }

      it { expect(installed_plugins).to eq(%w[quota tax]) }
    end

    describe "when adopt: plugins stops the fan-out" do
      let(:source) { super().merge("adopt" => ["plugins"]) }

      it { expect(installed_plugins).to eq(%w[ledger quota]) }
      it { expect(installed_skills).to be_empty }
    end
  end

  describe "tightening a filter after the fact" do
    let(:tightened) { source.merge("include_skills" => "/\\Abeta\\z/") }

    before do
      sources.install
      write_yaml(local_config, "sources" => [tightened])
      sources.install
    end

    it("unlinks what it no longer installs") { expect(installed_skills).to eq(%w[beta]) }
    it { expect(output).to include("skills/alpha: dropped by up") }

    describe "when the source is a marketplace" do
      let(:source) { { "name" => "market", "type" => "plugins", "repo" => marketplace(%w[quota ledger]), "path" => "plugins" } }
      let(:tightened) { source.merge("exclude_plugins" => "/\\Aledger\\z/") }

      it("removes the bundle copy") { expect(installed_plugins).to eq(%w[quota]) }
    end

    describe "when the source could not be enumerated" do
      let(:tightened) { source.merge("path" => "nowhere") }

      it("leaves its skills alone") { expect(installed_skills).to eq(%w[alpha beta gamma]) }
      it { expect(output).to include(".sources/up/nowhere does not exist") }
    end
  end

  describe "a leftover that is no longer a symlink" do
    before do
      sources.install
      FileUtils.rm_f(File.join(paths.skills, "alpha"))
      FileUtils.mkdir_p(File.join(paths.skills, "alpha"))
      write_yaml(local_config, "sources" => [source.merge("exclude_skills" => "/alpha/")])
      sources.install
    end

    it { expect(output).to include("skills/alpha is no longer installed by up but is not a symlink — left alone") }
    it { expect(File.directory?(File.join(paths.skills, "alpha"))).to be(true) }
  end

  describe "a manifest entry whose directory is gone" do
    let(:manifest_file) { File.join(paths.staging, "manifest.json") }
    let(:ghost) { File.join(tmp, "gone", "ghost") }

    before do
      sources.install
      File.write(manifest_file, JSON.generate("paths" => JSON.parse(File.read(manifest_file))["paths"].merge(ghost => "up")))
      sources.install
    end

    it("forgets it") { expect(JSON.parse(File.read(manifest_file))["paths"]).not_to have_key(ghost) }
  end

  describe "a manifest that is not JSON" do
    before do
      FileUtils.mkdir_p(paths.staging)
      File.write(File.join(paths.staging, "manifest.json"), "{")
      sources.install
    end

    it("starts a new one") { expect(installed_skills).to eq(%w[alpha beta gamma]) }
  end

  describe "previewing the unlinking under a dry run" do
    before do
      sources.install
      write_yaml(local_config, "sources" => [source.merge("exclude_skills" => "/alpha/")])
      sources.install(dry_run: true)
    end

    it { expect(output).to include("skills/alpha: dropped by up") }
    it("does not unlink") { expect(installed_skills).to eq(%w[alpha beta gamma]) }
  end

  describe "a dry run before anything was cloned" do
    before { sources.install(dry_run: true) }

    it { expect(output).to include("up: cloning #{repo}").and include("not cloned yet") }
    it("writes nothing") { expect(File.exist?(paths.staging)).to be(false) }
  end

  describe "a second run" do
    before { 2.times { sources.install } }

    it("pulls rather than clones") { expect(output).to include("up: updating .sources/up") }
    it { expect(installed_skills).to eq(%w[alpha beta gamma]) }
  end

  describe "a source whose repository cannot be cloned" do
    let(:repo) { File.join(tmp, "nowhere") }

    before { sources.install }

    it { expect(output).to include("up: git clone failed") }
    it { expect(installed_skills).to be_empty }
  end

  describe "-f" do
    before do
      sources.install
      FileUtils.touch(File.join(paths.staging, "up", "stale"))
      sources.install(force: true)
    end

    it("re-clones from scratch") { expect(File.exist?(File.join(paths.staging, "up", "stale"))).to be(false) }
    it { expect(installed_skills).to eq(%w[alpha beta gamma]) }
  end

  describe "a directory somebody else put in skills/" do
    before do
      FileUtils.mkdir_p(File.join(paths.skills, "alpha"))
      sources.install
    end

    it { expect(output).to include("alpha already exists and was not put there by agent-sync") }
    it { expect(File.symlink?(File.join(paths.skills, "alpha"))).to be(false) }

    describe "when -f reclaims it" do
      before { sources.install(force: true) }

      it { expect(File.symlink?(File.join(paths.skills, "alpha"))).to be(true) }
    end
  end

  # A repository that files its skills as `<thing>/skills/SKILL.md` gives
  # every one of them the same basename, and the fan-out names a skill after
  # its directory. ahmedasmar/devops-claude-skills has six.
  describe "two skills that would install under one name" do
    let(:repo) { upstream(%w[alpha/skills beta/skills], under: "") }
    let(:source) { { "name" => "up", "type" => "skills", "repo" => repo } }

    before { sources.install }

    it("keeps the first") { expect(installed_skills).to eq(%w[skills]) }
    it { expect(output).to include("would install both").and include("alpha/skills").and include("beta/skills") }
  end

  describe "the gem's own skills" do
    before do
      write_skill(File.join(paths.skills_source, "mine"))
      sources.install
    end

    it { expect(installed_skills).to eq(%w[alpha beta gamma mine]) }
    it { expect(File.readlink(File.join(paths.skills, "mine"))).to eq(File.join(paths.skills_source, "mine")) }
  end

  describe "agent targeting" do
    let(:agents) { [{ "name" => "claude" }, { "name" => "codex" }] }
    let(:config) { { "agents" => agents, "sources" => [source] } }
    let(:skills) { %w[alpha] }

    before { sources.install(executables: false) }

    describe "when it is aimed at an agent this machine is configured for" do
      let(:source) { super().merge("agents" => ["claude"]) }

      it { expect(installed_skills).to eq(%w[alpha]) }
    end

    describe "when it is aimed at an agent that is neither installed nor listed" do
      let(:source) { super().merge("agents" => ["kiro"]) }

      it { expect(installed_skills).to be_empty }
      it { expect(output).to include("for kiro, none of which this machine has") }
    end

    describe "when exclude_agents leaves somebody who would read it" do
      let(:source) { super().merge("exclude_agents" => ["codex"]) }

      it { expect(installed_skills).to eq(%w[alpha]) }
    end

    describe "when exclude_agents names every agent there is" do
      let(:source) { super().merge("exclude_agents" => %w[claude codex]) }

      it { expect(output).to include("excluded from claude, codex") }
    end

    describe "when the targeting later excludes a source it installed" do
      before do
        write_yaml(local_config, "agents" => agents, "sources" => [source.merge("agents" => ["kiro"])])
        sources.install(executables: false)
      end

      it("takes back what it installed") { expect(installed_skills).to be_empty }
    end

    describe "when nothing declares any agents" do
      let(:config) { { "sources" => [source.merge("agents" => ["kiro"])] } }

      it("ignores targeting entirely") { expect(installed_skills).to eq(%w[alpha]) }
    end
  end

  # Every one of these is a typo whose quiet outcome looks enough like
  # success to go unnoticed, so the run stops before it writes anything.
  describe "a configuration it will not guess past" do
    describe "when a filter key has no pattern" do
      let(:source) { super().merge("include_skills" => nil) }

      it { expect { sources.install }.to raise_error(Agent::Sync::ConfigError, /up: include_skills has no pattern/) }

      it "writes nothing" do
        expect { sources.install }.to raise_error(Agent::Sync::ConfigError)
        expect(File.directory?(paths.skills)).to be(false)
      end
    end

    describe "when a pattern does not compile" do
      let(:source) { super().merge("include_skills" => "/alpha(/") }

      it { expect { sources.install }.to raise_error(Agent::Sync::ConfigError, /is not a valid regular expression/) }
    end

    describe "when the file is not YAML" do
      before { File.write(local_config, "sources: [\n") }

      it { expect { sources.install }.to raise_error(Agent::Sync::ConfigError, %r{\A~/\.local/share/agent-sync/configuration\.yml: }) }
    end

    describe "when the top level is a list" do
      let(:config) { [source] }

      it { expect { sources.install }.to raise_error(Agent::Sync::ConfigError, /the top level is a array/) }
    end
  end
end
