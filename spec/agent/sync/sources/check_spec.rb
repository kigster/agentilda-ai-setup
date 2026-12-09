# frozen_string_literal: true

require "fileutils"
require "json"
require "json_schemer"
require "stringio"
require "tmpdir"
require "yaml"

# `#check`, and its agreement with resources/configuration.schema.json.
#
# The schema and the checks inside the installer say the
# same thing twice, in two dialects, because neither can do the other's job.
# The schema is what an editor and this suite can read; the installer's
# checks are what actually protect a run, and they cannot tell an editor
# anything.
#
# Two statements of one rule drift. So the same bad configurations are fed to
# both here, and both have to refuse them.
RSpec.describe Agent::Sync::Sources, "#check" do
  subject(:sources) { described_class.new(paths:, reporter:) }

  let(:resources) { File.expand_path("../../../../resources", __dir__) }
  let(:schema_document) { JSON.parse(File.read(File.join(resources, "configuration.schema.json"))) }
  let(:schema) { JSONSchemer.schema(schema_document) }
  let(:tmp) { Dir.mktmpdir("schema-agreement") }
  let(:paths) do
    Agent::Sync::Paths.new(resources:, work: File.join(tmp, "work"), agents: File.join(tmp, ".agents"),
                           claude: File.join(tmp, ".claude"), home: tmp)
  end
  let(:err) { StringIO.new }
  let(:reporter) { Agent::Sync::Reporter.new(err:, color: false) }
  let(:config_file) { File.join(paths.work, "configuration.yml") }
  let(:source) { { "name" => "up", "type" => "skills", "repo" => "git@example.com:x.git" } }
  let(:doc) { { "sources" => [source] } }

  before do
    FileUtils.mkdir_p(paths.work)
    File.write(config_file, YAML.dump(doc))
  end

  after { FileUtils.rm_rf(tmp) }

  # @return [Boolean] whether the schema accepts the document
  def schema_accepts? = schema.validate(doc).none?

  # @return [Boolean] whether the installer accepts the document
  def installer_accepts?
    sources.check
    true
  rescue Agent::Sync::ConfigError
    false
  end

  it { expect(sources.check).to be_a(Agent::Sync::Sources::Configuration) }

  it "says it is valid" do
    sources.check
    expect(err.string).to include("~/work/configuration.yml is valid")
  end

  describe "when there is no configuration" do
    before { FileUtils.rm_f(config_file) }

    it { expect { sources.check }.to raise_error(Agent::Sync::ConfigError, /no configuration to check/) }

    it "seeds nothing, though there is an example to seed from" do
      expect { sources.check }.to raise_error(Agent::Sync::ConfigError)
      expect(File.exist?(config_file)).to be(false)
    end
  end

  describe "when a source is invalid" do
    let(:source) { super().merge("type" => "wat") }

    it("names the file and the source") { expect { sources.check }.to raise_error(Agent::Sync::ConfigError, /configuration\.yml: up: type: "wat"/) }
  end

  describe "the committed example, which is the file everyone starts from" do
    let(:doc) { YAML.safe_load_file(paths.example_config) }

    it { expect(schema.validate(doc).map { "#{it["data_pointer"]} #{it["type"]}" }).to be_empty }
  end

  it("declares the 2020-12 dialect, whose unevaluatedProperties this leans on") { expect(schema_document["$schema"]).to eq("https://json-schema.org/draft/2020-12/schema") }

  # `additionalProperties: false` could not express the misspelled-key case:
  # `repo` is evaluated inside a `oneOf` branch, so it would be rejected along
  # with the typo. Catching the typo while admitting the branch's own keys is
  # what `unevaluatedProperties` is for, and it is why the schema is 2020-12.
  {
    "a plain skills source" => [{}, true],
    "a misspelled include_skills" => [{ "include_skils" => "/x/" }, false],
    "both include_skills and exclude_skills, which apply in order" => [{ "include_skills" => "/a/", "exclude_skills" => "/b/" }, true],
    "a filter key with nothing under it" => [{ "include_skills" => nil }, false],
    "both agents and exclude_agents" => [{ "agents" => ["claude"], "exclude_agents" => ["codex"] }, false],
    "install: on a source that clones" => [{ "install" => "true" }, false],
    "a plugin filter on a skills source" => [{ "include_plugins" => "/x/" }, false],
    "adopt: on a skills source" => [{ "adopt" => ["plugins"] }, false],
    "a type nothing implements" => [{ "type" => "wat" }, false],
    "a command source" => [{ "type" => "command", "repo" => nil, "install" => "true" }, true],
    "a command with nothing to run" => [{ "type" => "command", "repo" => nil }, false],
    "repo: on a command source" => [{ "type" => "command", "install" => "t" }, false],
    "an adopt: nothing recognises" => [{ "type" => "command", "repo" => nil, "install" => "t", "adopt" => ["commands"] }, false],
    "a framework source" => [{ "type" => "framework", "repo" => nil, "install" => "true" }, true],
    "a framework aimed at one agent" => [{ "type" => "framework", "repo" => nil, "install" => "true", "agents" => ["claude"] }, true],
    "a framework with nothing to run" => [{ "type" => "framework", "repo" => nil }, false],
    "repo: on a framework source" => [{ "type" => "framework", "install" => "t" }, false],
    "include_skills on a framework source" => [{ "type" => "framework", "repo" => nil, "install" => "t", "include_skills" => "/x/" }, false],
    "exclude_plugins on a framework source" => [{ "type" => "framework", "repo" => nil, "install" => "t", "exclude_plugins" => "/x/" }, false],
    "adopt: on a framework source" => [{ "type" => "framework", "repo" => nil, "install" => "t", "adopt" => ["skills"] }, false],
    "path: on a framework source" => [{ "type" => "framework", "repo" => nil, "install" => "t", "path" => "x" }, false]
  }.each do |label, (over, acceptable)|
    describe "with #{label}" do
      let(:source) { super().merge(over).reject { |key, value| key == "repo" && value.nil? } }

      it("the schema agrees") { expect(schema_accepts?).to be(acceptable) }
      it("the installer agrees") { expect(installer_accepts?).to be(acceptable) }
    end
  end

  describe "keys nothing reads" do
    {
      "a misspelled top-level key" => [{ "sorces" => [] }, false],
      "update: on a tool entry, which both of them read" => [{ "executables" => [{ "name" => "bt", "installer" => "curl x | sh", "update" => "bt update" }] }, true],
      "a misspelled key on an agent" => [{ "agents" => [{ "name" => "claude", "instaler" => "curl x | sh" }] }, false]
    }.each do |label, (document, acceptable)|
      describe "with #{label}" do
        let(:doc) { document }

        it("the schema agrees") { expect(schema_accepts?).to be(acceptable) }
        it("the installer agrees") { expect(installer_accepts?).to be(acceptable) }
      end
    end
  end
end
