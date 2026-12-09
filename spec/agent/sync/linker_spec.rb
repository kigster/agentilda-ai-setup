# frozen_string_literal: true

require "date"
require "stringio"
require "tmpdir"

# Every example builds a real home in a temp directory and asserts on what
# landed on disk. The linker's whole job is the filesystem, so faking it would
# test the fake.
RSpec.describe Agent::Sync::Linker do
  subject(:summary) { linker.call }

  let(:linker) { described_class.new(paths:, reporter:, dry_run:, force:, runner:) }
  let(:home) { Dir.mktmpdir("linker-home") }
  let(:paths) do
    Agent::Sync::Paths.new(resources: home, work: home, agents: at(".agents"), claude: at(".claude"), home:)
  end
  let(:err) { StringIO.new }
  let(:reporter) { Agent::Sync::Reporter.new(err:, color: false) }
  let(:dry_run) { false }
  let(:force) { false }
  let(:runner) { class_double(Kernel, system: true) }
  let(:today) { Date.today.iso8601 }
  let(:output) { err.string }
  # One of everything the copy puts in ~/.agents, as path => content.
  let(:files) do
    {
      ".agents/config/AGENTS.md" => "# instructions\n",
      ".agents/agents/yoda-writer.md" => "# a specialist\n",
      ".agents/commands/plan-run.md" => "# a command\n",
      ".agents/context/about.md" => "# reference\n",
      ".agents/plugins/a-bundle/plugin.json" => "{}\n",
      ".agents/skills/create-plan/SKILL.md" => "---\nname: create-plan\n---\n"
    }
  end
  # Symlinks already on disk before the run, as path => target.
  let(:links) { {} }

  before do
    files.each do |rel, body|
      FileUtils.mkdir_p(File.dirname(at(rel)))
      File.write(at(rel), body)
    end
    links.each do |rel, target|
      FileUtils.mkdir_p(File.dirname(at(rel)))
      File.symlink(target, at(rel))
    end
  end

  after { FileUtils.rm_rf(home) }

  # @param rel [String] a path below the temp home
  # @return [String] its absolute path
  def at(rel) = File.join(home, rel)

  describe "when the home is fresh" do
    it { is_expected.to have_attributes(linked: 7, already: 0, skipped: 1, pruned: 0, conflicts: 0) }
    it { is_expected.not_to be_conflicts }

    describe "the links it writes" do
      subject { %w[AGENTS.md .claude/CLAUDE.md .claude/commands .claude/skills].map { File.readlink(at(it)) } }

      before { linker.call }

      it { is_expected.to eq(%w[.agents/config/AGENTS.md ../.agents/config/AGENTS.md ../.agents/commands ../.agents/skills]) }
    end

    # config holds AGENTS.md, which already reaches Claude as CLAUDE.md.
    describe "~/.claude/config" do
      subject { File.exist?(at(".claude/config")) }

      before { linker.call }

      it { is_expected.to be(false) }
    end

    # Relative and inside $HOME, so a tree built under one home cannot reach
    # into another, which is what makes a throwaway home a real test.
    describe "every link under the home" do
      subject do
        Dir.glob(at("**/*"), File::FNM_DOTMATCH).select { File.symlink?(it) }.map { File.readlink(it) }
      end

      before { linker.call }

      it { is_expected.not_to be_empty }
      it { is_expected.to all(start_with(".")) }
    end

    describe "the report" do
      subject { output }

      before { linker.call }

      it { is_expected.to include("~/.claude/commands -> ../.agents/commands") }
      it { is_expected.to include("config not shared") }
      it { is_expected.to include("linked 7   already 0   skipped 1   pruned 0   conflicts 0") }
      it { is_expected.not_to include("left alone") }
    end
  end

  describe "when it has already run once" do
    before { linker.call }

    it { is_expected.to have_attributes(linked: 0, already: 7, conflicts: 0) }
  end

  # On a machine set up the old way ~/.agents is a link to a checkout, and a
  # stale link written against the checkout's own path still aimed into it.
  describe "when ~/.agents is a link to a checkout, the old way" do
    let(:files) do
      super().transform_keys { it.sub(".agents/", "checkout/") }.merge(".claude/skills/mine/SKILL.md" => "# mine\n")
    end
    let(:links) { { ".agents" => "checkout", ".claude/skills/gone" => "../../checkout/skills/gone" } }

    it { is_expected.to have_attributes(linked: 7, pruned: 1, conflicts: 0) }
  end

  describe "the gems it installs" do
    before { linker.call }

    it { expect(runner).to have_received(:system).with("gem", "install", "openlanes", "-N") }
    it { expect(runner).to have_received(:system).with("gem", "install", "agent-lock", "-N") }

    describe "when an install fails" do
      subject { output }

      let(:runner) { class_double(Kernel, system: false) }

      it { is_expected.to include("gem install openlanes failed, continuing") }
    end
  end

  describe "when ~/AGENTS.md is a real file" do
    let(:files) { super().merge("AGENTS.md" => "my own instructions\n") }

    it { is_expected.to have_attributes(linked: 7, conflicts: 0) }

    describe "the saved copy" do
      subject { File.read(at("AGENTS.md.backup.on.#{today}")) }

      before { linker.call }

      it { is_expected.to eq("my own instructions\n") }
    end

    describe "the link over it" do
      subject { File.readlink(at("AGENTS.md")) }

      before { linker.call }

      it { is_expected.to eq(".agents/config/AGENTS.md") }
    end

    describe "the report" do
      subject { output }

      before { linker.call }

      it { is_expected.to include("~/AGENTS.md was a real file, saved as AGENTS.md.backup.on.#{today}") }
    end

    # A backup that lands on an earlier backup is not one, and twice in a day
    # is the ordinary case rather than the odd one.
    describe "when a backup from today is already there" do
      subject { %W[AGENTS.md.backup.on.#{today} AGENTS.md.backup.on.#{today}-2].map { File.read(at(it)) } }

      let(:files) { super().merge("AGENTS.md.backup.on.#{today}" => "first\n") }

      before { linker.call }

      it { is_expected.to eq(["first\n", "my own instructions\n"]) }
    end

    describe "when it is a dry run" do
      subject { File.read(at("AGENTS.md")) }

      let(:dry_run) { true }

      before { linker.call }

      it { is_expected.to eq("my own instructions\n") }
      it { expect(Dir.glob(at("AGENTS.md.backup.on.*"))).to be_empty }
      it { expect(File.exist?(at(".claude"))).to be(false) }
      it { expect(output).to include("was a real file").and include("dry run, nothing will be written") }
      it { expect(runner).not_to have_received(:system) }
    end
  end

  describe "when ~/.claude/CLAUDE.md is a real file" do
    subject { File.read(at(".claude/CLAUDE.md.backup.on.#{today}")) }

    let(:files) { super().merge(".claude/CLAUDE.md" => "my own claude md\n") }

    before { linker.call }

    it { is_expected.to eq("my own claude md\n") }
    it { expect(File.readlink(at(".claude/CLAUDE.md"))).to eq("../.agents/config/AGENTS.md") }
  end

  # Only the two instruction links move anything aside. The alternative is
  # quietly renaming something somebody put there on purpose.
  describe "when a real file sits where a shared folder goes" do
    let(:files) { super().merge(".claude/context" => "a real file where a folder goes\n") }

    it { is_expected.to have_attributes(linked: 6, conflicts: 1) }
    it { is_expected.to be_conflicts }

    describe "the file" do
      subject { File.read(at(".claude/context")) }

      before { linker.call }

      it { is_expected.to eq("a real file where a folder goes\n") }
      it { expect(Dir.glob(at(".claude/context.backup.on.*"))).to be_empty }
      it { expect(output).to include("~/.claude/context exists and is not a symlink, left untouched") }
      it { expect(output).to include("Some targets were left alone") }
    end
  end

  # What a moved target leaves behind: ~/AGENTS.md aimed at a file that
  # stopped existing, and every agent quietly read no instructions at all.
  describe "when ~/AGENTS.md resolves to nothing" do
    subject { File.readlink(at("AGENTS.md")) }

    let(:links) { { "AGENTS.md" => ".agents/AGENTS.md" } }

    before { linker.call }

    it { is_expected.to eq(".agents/config/AGENTS.md") }
    it { expect(output).to include("~/AGENTS.md repointed from .agents/AGENTS.md, which resolved to nothing") }
  end

  describe "when a link points somewhere else that exists" do
    let(:files) { super().merge("elsewhere/README.md" => "someone else's\n") }
    let(:links) { { ".claude/context" => "../elsewhere" } }

    it { is_expected.to have_attributes(linked: 6, conflicts: 1) }

    describe "the link" do
      subject { File.readlink(at(".claude/context")) }

      before { linker.call }

      it { is_expected.to eq("../elsewhere") }
      it { expect(output).to include("~/.claude/context points at ../elsewhere, pass --force to repoint it") }
    end

    describe "when forced" do
      subject { File.readlink(at(".claude/context")) }

      let(:force) { true }

      before { linker.call }

      it { is_expected.to eq("../.agents/context") }
      it { expect(output).to include("~/.claude/context repointed from ../elsewhere") }
    end
  end

  # ~/.claude/plugins is Claude's own directory on any machine it has ever
  # managed a plugin on, so it takes one link per bundle beside Claude's files.
  describe "when ~/.claude/plugins is a real directory" do
    subject { File.readlink(at(".claude/plugins/a-bundle")) }

    let(:files) { super().merge(".claude/plugins/installed_plugins.json" => %({"claude":"state"})) }

    before { linker.call }

    it { is_expected.to eq("../../.agents/plugins/a-bundle") }
    it { expect(File.read(at(".claude/plugins/installed_plugins.json"))).to eq(%({"claude":"state"})) }
    it { expect(output).to include("plugins is a real directory, linking its children") }
  end

  describe "when ~/.claude/skills is a real directory holding stale links" do
    let(:files) { super().merge(".claude/skills/mine/SKILL.md" => "# a real skill\n") }
    let(:links) do
      { ".claude/skills/gone" => "../../.agents/skills/gone",
        ".claude/skills/foreign" => "../../nowhere/foreign",
        ".agents/skills/broken" => "missing" }
    end

    it { is_expected.to have_attributes(linked: 7, pruned: 1, conflicts: 1) }

    describe "the link to a skill ~/.agents no longer has" do
      subject { File.symlink?(at(".claude/skills/gone")) }

      before { linker.call }

      it { is_expected.to be(false) }
      it { expect(output).to include("skills/gone removed") }
    end

    describe "the broken link that points outside ~/.agents" do
      subject { File.symlink?(at(".claude/skills/foreign")) }

      before { linker.call }

      it { is_expected.to be(true) }
      it { expect(output).to include("skills/foreign is broken but points outside") }
    end

    describe "the skills it links in" do
      subject { File.readlink(at(".claude/skills/create-plan")) }

      before { linker.call }

      it { is_expected.to eq("../../.agents/skills/create-plan") }
      it { expect(File.exist?(at(".claude/skills/broken"))).to be(false) }
      it { expect(File.directory?(at(".claude/skills/mine"))).to be(true) }
    end

    describe "when it is a dry run" do
      let(:dry_run) { true }

      before { linker.call }

      it { expect(File.symlink?(at(".claude/skills/gone"))).to be(true) }
    end
  end

  describe "when a folder that is not descended into is a real directory" do
    let(:files) { super().merge(".claude/context/notes.md" => "# mine\n") }

    it { is_expected.to have_attributes(linked: 6, skipped: 2, conflicts: 0) }
  end

  describe "when ~/.agents does not exist" do
    let(:files) { {} }

    it { expect { linker.call }.to raise_error(described_class::MissingSourceError, /does not exist/) }
    it { expect { linker.call }.to raise_error(an_object_having_attributes(exit_code: 66)) }

    describe "when it is a dry run" do
      let(:dry_run) { true }

      it { is_expected.to have_attributes(linked: 0, already: 0, skipped: 0, pruned: 0, conflicts: 0) }
      it { expect { linker.call }.to change { output }.to include("does not exist yet") }
    end
  end

  describe "when ~/.agents has no AGENTS.md" do
    let(:files) { super().except(".agents/config/AGENTS.md") }

    it { expect { linker.call }.to raise_error(described_class::MissingSourceError, /no AGENTS.md/) }
  end

  describe described_class::RelativeTarget do
    subject { described_class.call(dest:, source:, home: "/home/alan") }

    let(:dest) { "/home/alan/.claude/skills/foo" }
    let(:source) { "/home/alan/.agents/skills/foo" }

    it { is_expected.to eq("../../.agents/skills/foo") }

    describe "when the source lies outside the home" do
      let(:source) { "/opt/agents/skills/foo" }

      it { is_expected.to eq("/opt/agents/skills/foo") }
    end

    describe "when the link sits in the home itself" do
      let(:dest) { "/home/alan/AGENTS.md" }

      it { is_expected.to eq(".agents/skills/foo") }
    end
  end
end
