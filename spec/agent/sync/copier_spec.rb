# frozen_string_literal: true

RSpec::Matchers.define_negated_matcher :not_change, :change unless RSpec::Matchers.method_defined?(:not_change)

# Ported from the copy examples in spec/install_spec.rb, against the layout the
# gem has now: shipped files under resources/, generated ones in a work dir.
# Every example builds a real tree in a temp directory and asserts on disk.
RSpec.describe Agent::Sync::Copier do
  subject(:summary) { copier.call }

  let(:copier) { described_class.new(paths:, reporter:, dry_run:, force:, only:) }
  let(:dry_run) { false }
  let(:force) { false }
  let(:only) { [] }
  let(:tmp) { File.realpath(Dir.mktmpdir("copier")) }
  let(:home) { File.join(tmp, "home") }
  let(:gem_root) { File.join(tmp, "gem") }
  let(:sources) { File.join(tmp, "sources") }
  let(:paths) do
    Agent::Sync::Paths.new(resources: File.join(gem_root, "resources"), work: File.join(tmp, "work"),
                           agents: File.join(home, ".agents"), claude: File.join(home, ".claude"), home:)
  end
  let(:err) { StringIO.new }
  let(:reporter) { Agent::Sync::Reporter.new(err:, color: false) }
  let(:quiet) { Agent::Sync::Reporter.new(err: StringIO.new, color: false) }
  let(:first_install) { described_class.new(paths:, reporter: quiet).call }
  let(:output) { err.string }
  let(:installed) { Dir.glob("**/*", base: paths.agents, flags: File::FNM_DOTMATCH) }

  # One of everything the copy table names. skills/ is built as a link into a
  # source checkout, which is what the sources build does and the reason the
  # copy resolves links.
  before do
    write(paths.resources, "config/AGENTS.md", "# instructions\n")
    write(paths.resources, "commands/plan-run.md", "# a command\n")
    write(paths.resources, "context/about.md", "# reference\n")
    write(paths.resources, "bin/setup-worktree", "#!/usr/bin/env bash\n", mode: 0o755)
    write(gem_root, "exe/pr-review-labels", "#!/usr/bin/env ruby\n", mode: 0o755)
    write(sources, "create-plan/SKILL.md", "---\nname: create-plan\n---\n")
    write(paths.plugins, "a-bundle/plugin.json", "{}\n")
    FileUtils.mkdir_p(paths.skills)
    FileUtils.ln_s(File.join(sources, "create-plan"), File.join(paths.skills, "create-plan"))
  end

  after { FileUtils.rm_rf(tmp) }

  # @param root [String]
  # @param path [String] relative to root
  # @param body [String]
  # @param mode [Integer, nil]
  # @return [void]
  def write(root, path, body, mode: nil)
    full = File.join(root, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, body)
    File.chmod(mode, full) if mode
  end

  # @param path [String] relative to ~/.agents
  # @return [String]
  def agents_file(path) = File.join(paths.agents, path)

  describe "a first install" do
    its(:copied) { is_expected.to eq(6) }
    its(:existing) { is_expected.to eq(0) }
    its(:skipped) { is_expected.to eq(0) }
    its(:conflicts) { is_expected.to eq(0) }

    describe "the tree it leaves" do
      subject { installed }

      before { copier.call }

      it "flattens resources and the work dir into the layout Linker expects" do
        expect(installed).to include("config/AGENTS.md", "commands/plan-run.md", "context/about.md",
                                     "skills/create-plan/SKILL.md", "plugins/a-bundle/plugin.json",
                                     "bin/setup-worktree", "bin/pr-review-labels")
      end

      it "resolves every symlink, so what it leaves needs no gem or work dir" do
        expect(installed.select { File.symlink?(agents_file(it)) }).to be_empty
      end
    end

    describe "pr-review-labels" do
      subject(:script) { agents_file("bin/pr-review-labels") }

      before { copier.call }

      it { is_expected.to(satisfy { File.executable?(it) && !File.symlink?(it) }) }
      it { expect(File.read(script)).to eq("#!/usr/bin/env ruby\n") }
    end

    describe "after the work dir and its sources are deleted" do
      subject { File.read(agents_file("skills/create-plan/SKILL.md")) }

      before do
        copier.call
        FileUtils.rm_rf([paths.work, sources])
      end

      it { is_expected.to include("create-plan") }
    end

    describe "the report" do
      subject { output }

      before { copier.call }

      it { is_expected.to include("copied 6   already there 0   skipped 0   conflicts 0") }
      it { is_expected.not_to include("Re-run with --force") }
    end
  end

  describe "a second install" do
    before do
      first_install
      File.write(agents_file("config/AGENTS.md"), "edited by hand\n")
      File.write(agents_file("context/about.md"), "edited by hand\n")
    end

    its(:copied) { is_expected.to eq(0) }
    its(:existing) { is_expected.to eq(6) }
    its(:conflicts) { is_expected.to eq(1) }

    describe "what it leaves alone" do
      subject { [agents_file("config/AGENTS.md"), agents_file("context/about.md")].map { File.read(it) } }

      before { copier.call }

      it { is_expected.to all(eq("edited by hand\n")) }
    end

    describe "the report" do
      subject { output }

      before { copier.call }

      it { is_expected.to include("config/AGENTS.md already there, pass --force to replace it") }
      it { is_expected.to include("context nothing new, 1 already there") }
      it { is_expected.to include("Nothing already installed was replaced") }
    end
  end

  describe "a second install that brings new items" do
    before do
      first_install
      write(paths.resources, "commands/plan-new.md", "# another command\n")
      write(paths.skills, "fresh-skill/SKILL.md", "---\nname: fresh-skill\n---\n")
    end

    its(:copied) { is_expected.to eq(2) }

    describe "the tree it leaves" do
      subject { installed }

      before { copier.call }

      it { is_expected.to include("commands/plan-new.md", "skills/fresh-skill/SKILL.md") }
    end

    describe "the report" do
      subject { output }

      before { copier.call }

      it { is_expected.to include("commands/plan-new.md new", "skills/fresh-skill new") }
      it { is_expected.to include("commands 1 new, skipped 1 already there") }
      it { is_expected.not_to include("commands/plan-run.md") }
    end

    describe "when it is a dry run" do
      subject { installed }

      let(:dry_run) { true }

      before { copier.call }

      it { is_expected.not_to include("commands/plan-new.md") }
      it { expect(output).to include("commands/plan-new.md new") }
    end
  end

  describe "a second install, forced" do
    let(:force) { true }

    before do
      first_install
      File.write(agents_file("context/about.md"), "edited by hand\n")
    end

    its(:copied) { is_expected.to eq(6) }
    its(:existing) { is_expected.to eq(0) }

    describe "what it replaces" do
      subject { File.read(agents_file("context/about.md")) }

      before { copier.call }

      it { is_expected.to eq("# reference\n") }
    end
  end

  describe "a dry run on a fresh machine" do
    let(:dry_run) { true }

    its(:copied) { is_expected.to eq(6) }

    it "writes nothing at all" do
      expect { summary }.not_to(change { File.exist?(home) })
    end

    it "says so" do
      summary
      expect(output).to include("dry run: nothing will be written")
    end
  end

  describe "narrowing the copy" do
    subject { Dir.children(paths.agents).sort }

    before { copier.call }

    describe "when only commands" do
      let(:only) { %i[commands] }

      it { is_expected.to eq(%w[commands]) }
    end

    describe "when skills and plugins" do
      let(:only) { %w[skills plugins] }

      it { is_expected.to eq(%w[plugins skills]) }
    end

    describe "when only commands and no skills were built" do
      let(:only) { %i[commands] }

      before { FileUtils.rm_rf(paths.skills) }

      it { is_expected.to eq(%w[commands]) }
    end
  end

  describe "an unknown selection" do
    let(:only) { %i[agents] }

    it { expect { copier }.to raise_error(Agent::Sync::UsageError, "cannot copy only agents") }
  end

  describe "when the build produced no skills" do
    before { FileUtils.rm_rf(paths.skills) }

    it { expect { summary }.to raise_error(described_class::NotBuilt, "no skills/ to copy") }
    it { expect(described_class::NotBuilt.new.exit_code).to eq(70) }

    it "stops before writing anything" do
      expect { summary }.to raise_error(described_class::NotBuilt).and(not_change { File.exist?(home) })
    end

    it "says why, and that there is no configuration either" do
      expect { summary }.to raise_error(described_class::NotBuilt)
      expect(output).to include("generated from configuration.yml", "no configuration.yml yet")
    end

    describe "when a configuration exists" do
      before { write(paths.work, "configuration.yml", "sources: []\n") }

      it "does not claim there is none" do
        expect { summary }.to raise_error(described_class::NotBuilt)
        expect(output).not_to include("no configuration.yml yet")
      end
    end

    describe "when it is a dry run" do
      let(:dry_run) { true }

      its(:skipped) { is_expected.to eq(1) }
    end
  end

  describe "when the build produced no plugins" do
    before { FileUtils.rm_rf(paths.plugins) }

    its(:skipped) { is_expected.to eq(1) }
    its(:copied) { is_expected.to eq(5) }

    it "warns that nothing builds one, rather than shrugging" do
      summary
      expect(output).to include("plugins not built: nothing configured installs one")
    end
  end

  describe "when the gem ships no context" do
    before { FileUtils.rm_rf(File.join(paths.resources, "context")) }

    its(:skipped) { is_expected.to eq(1) }

    it "notes it as not shipped" do
      summary
      expect(output).to include("context not in the gem's resources")
    end
  end

  describe "when a skill is a dangling link" do
    before { FileUtils.ln_s(File.join(sources, "gone"), File.join(paths.skills, "gone")) }

    it { expect { summary }.to raise_error(Agent::Sync::Error, /could not copy .*gone/) }
  end

  # ~/.agents being a link to a checkout is the arrangement this replaces, and
  # replacing it is what breaks a machine already set up that way.
  describe "when ~/.agents is a symlink" do
    before do
      FileUtils.mkdir_p([home, File.join(tmp, "checkout")])
      FileUtils.ln_s(File.join(tmp, "checkout"), paths.agents)
    end

    it { expect { summary }.to raise_error(described_class::LinkedHome, /is a symlink to/) }
    it { expect(described_class::LinkedHome.new.exit_code).to eq(65) }

    it "leaves the link where it is" do
      expect { summary }.to raise_error(described_class::LinkedHome).and(not_change { File.symlink?(paths.agents) })
    end

    describe "when forced" do
      subject { File.ftype(paths.agents) }

      let(:force) { true }

      before { copier.call }

      it { is_expected.to eq("directory") }
    end
  end

  describe Agent::Sync::Copier::PathHint do
    subject(:hint) { described_class.new(paths:, reporter:, path:).call }

    describe "when ~/.agents/bin is not on PATH" do
      let(:path) { "/usr/bin:/bin" }

      it "says how to put it there" do
        hint
        expect(output).to include("Not on PATH", %(export PATH="$HOME/.agents/bin:$PATH"))
      end
    end

    describe "when it already is" do
      let(:path) { "#{paths.agents}/bin:/usr/bin" }

      it "says nothing" do
        hint
        expect(output).to be_empty
      end
    end
  end
end
