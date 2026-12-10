# frozen_string_literal: true

require_relative "sandbox"

# `sh` stands in for an installed binary: every machine that can run this
# suite has one on PATH, and none has an executable called
# `definitely-not-an-agent`, so neither case needs PATH rearranged under it.
RSpec.describe Agent::Sync::Sources, "#tools" do
  subject(:sources) { described_class.new(paths:, reporter:, runner:, input:) }

  include_context "with a sources sandbox"

  let(:agents) { [{ "name" => "sh" }] }
  let(:config) { { "agents" => agents } }

  describe "agents, when one is already installed" do
    before { sources.tools("agents") }

    it("says where it found it") { expect(output).to match(%r{✓ sh /\S*/sh\b}) }
  end

  describe "agents, when one is missing" do
    let(:agents) { [{ "name" => "definitely-not-an-agent", "installer" => "curl https://example.com | sh" }] }

    before { sources.tools("agents") }

    it("shows the command it would run") { expect(output).to include("not installed").and include("curl https://example.com | sh") }
  end

  describe "agents, when a missing one has no installer" do
    let(:agents) { [{ "name" => "definitely-not-an-agent" }] }

    before { sources.tools("agents") }

    it { expect(output).to include("no installer:") }
  end

  describe "agents install" do
    let(:agents) { [{ "name" => "definitely-not-an-agent", "installer" => "exit 3" }] }

    describe "when the installer fails" do
      before { despite_failures { sources.tools("agents", "install") } }

      it { expect(output).to include("installer exited 3") }
      it { expect { sources.tools("agents", "install") }.to raise_error(Agent::Sync::Sources::InstallerFailed, "agents: definitely-not-an-agent failed") }
    end

    describe "when the installer works" do
      let(:agents) { [{ "name" => "definitely-not-an-agent", "installer" => "echo RAN" }] }

      before { sources.tools("agents", "install") }

      it { expect(output).to include("RAN").and include("definitely-not-an-agent installed") }
    end

    describe "under a dry run" do
      before { sources.tools("agents", "install", dry_run: true) }

      it("names the command rather than running it") { expect(output).to include("would run: exit 3") }
    end

    describe "when the name is not on the list" do
      it { expect { sources.tools("agents", "install", ["nosuch"]) }.to raise_error(Agent::Sync::ConfigError, /not listed under agents: nosuch/) }
    end
  end

  describe "agents, when an entry has no name" do
    let(:agents) { [{ "installer" => "true" }] }

    it { expect { sources.tools("agents") }.to raise_error(Agent::Sync::ConfigError, /has no name/) }
  end

  # `update:` is the vendor's own way of bringing an entry already here up
  # to date. A sync that reinstalled every CLI it found would be a different
  # tool, so nothing but the verb itself reaches this.
  describe "agents update" do
    before { despite_failures { sources.tools("agents", "update") } }

    describe "when one is installed" do
      let(:agents) { [{ "name" => "sh", "update" => "exit 0" }] }

      it { expect(output).to include("sh updated") }
    end

    describe "when the update fails" do
      let(:agents) { [{ "name" => "sh", "update" => "exit 3" }] }

      it { expect(output).to include("update exited 3") }
      it { expect { sources.tools("agents", "update") }.to raise_error(Agent::Sync::Sources::InstallerFailed, "agents: sh failed") }
    end

    # Updating something absent is installing it, which is the other verb.
    describe "when one is not installed" do
      let(:agents) { [{ "name" => "definitely-not-an-agent", "installer" => "exit 3", "update" => "exit 3" }] }

      it { expect(output).to include("not installed").and include("agents install definitely-not-an-agent") }
      it { expect(output).not_to include("exited 3") }
    end

    describe "when an entry states none" do
      it { expect(output).to include("no update: to run") }
    end
  end

  describe "agents update under a dry run" do
    let(:agents) { [{ "name" => "sh", "update" => "exit 3" }] }

    before { sources.tools("agents", "update", dry_run: true) }

    it("names the command rather than running it") { expect(output).to include("would run: exit 3") }
  end

  describe "agents update narrowed to names" do
    let(:agents) { [{ "name" => "sh", "update" => "exit 3" }, { "name" => "env", "update" => "exit 4" }] }

    before { despite_failures { sources.tools("agents", "update", ["env"]) } }

    it { expect(output).to include("update exited 4") }
    it { expect(output).not_to include("exited 3") }
  end

  describe "agents update of a name not on the list" do
    let(:agents) { [{ "name" => "sh", "update" => "true" }] }

    it { expect { sources.tools("agents", "update", ["nosuch"]) }.to raise_error(Agent::Sync::ConfigError, /not listed under agents: nosuch/) }
  end

  describe "agents update that is not a command line" do
    let(:agents) { [{ "name" => "sh", "update" => 42 }] }

    it { expect { sources.tools("agents", "update") }.to raise_error(Agent::Sync::ConfigError, /update: must be a command line/) }
  end

  # `exists:` is the vendor's own way of answering "is this here?", for the
  # tools where being on PATH under your own name is not that question.
  describe "agents with exists:" do
    describe "when the check passes, whatever PATH says" do
      let(:agents) { [{ "name" => "definitely-not-an-agent", "installer" => "exit 3", "exists" => "true" }] }

      before { sources.tools("agents", "install") }

      it { expect(output).to include("`true` says yes") }
      it { expect(output).not_to include("exited 3") }
    end

    describe "when the check fails, though the name is on PATH" do
      let(:agents) { [{ "name" => "sh", "installer" => "exit 3", "exists" => "false" }] }

      before { despite_failures { sources.tools("agents", "install") } }

      it("runs the installer") { expect(output).to include("installer exited 3") }
    end

    # A probe that printed would bury the run's own report.
    describe "when the check prints" do
      let(:probe) { File.join(tmp, "probe").tap { File.write(it, "#!/bin/sh\necho LOUD\necho LOUDER >&2\n") && File.chmod(0o755, it) } }
      let(:agents) { [{ "name" => "definitely-not-an-agent", "exists" => probe }] }

      before { sources.tools("agents") }

      it("keeps its output out of the run") { expect(output).not_to include("LOUD") }
    end

    describe "when it is not a command line" do
      let(:agents) { [{ "name" => "sh", "exists" => 42 }] }

      it { expect { sources.tools("agents") }.to raise_error(Agent::Sync::ConfigError, /exists: must be a command line/) }
    end

    describe "under -f, however the check answered" do
      let(:agents) { [{ "name" => "definitely-not-an-agent", "installer" => "exit 3", "exists" => "true" }] }

      before { despite_failures { sources.tools("agents", "install", force: true) } }

      it("installs anyway") { expect(output).to include("(reinstalling)").and include("installer exited 3") }
    end
  end

  # The second block of binaries: same shape, same rules, installed straight
  # after `agents:`. It differs only in that nothing is matched against it.
  describe "with no configuration at all" do
    let(:config) { nil }

    it { expect { sources.tools("agents") }.to raise_error(Agent::Sync::ConfigError, /no configuration .*agent-sync config install/) }

    it "seeds nothing, even for a report" do
      expect { sources.tools("agents", "install", dry_run: true) }.to raise_error(Agent::Sync::ConfigError)
      expect(File).not_to exist(local_config)
    end
  end

  describe "executables" do
    let(:config) { { "executables" => [{ "name" => "definitely-not-a-binary", "installer" => "exit 3" }] } }

    describe "reported" do
      before { sources.tools("executables") }

      it { expect(output).to include("not installed").and include("`agent-sync executables install definitely-not-a-binary` runs: exit 3") }
    end

    describe "installed" do
      before { despite_failures { sources.tools("executables", "install") } }

      it { expect(output).to include("installer exited 3") }
    end

    describe "when there is no block at all" do
      let(:config) { { "agents" => agents } }

      before { sources.tools("executables") }

      it { expect(output).to include("no executables: block in ~/.local/share/agent-sync/configuration.yml") }
    end

    describe "when the name is not on the list" do
      it { expect { sources.tools("executables", "install", ["nosuch"]) }.to raise_error(Agent::Sync::ConfigError, /not listed under executables: nosuch/) }
    end

    # An executable is not a reader of skills, so a source aimed at one has
    # nobody to install for. Only `agents:` answers that question.
    describe "and a source's agents:" do
      let(:config) do
        { "agents" => [{ "name" => "claude" }], "executables" => [{ "name" => "bt" }],
          "sources" => [{ "name" => "up", "type" => "skills", "repo" => "git@example.com:x.git", "agents" => ["bt"] }] }
      end

      before { sources.install(dry_run: true) }

      it("are not matched against each other") { expect(output).to include("none of which this machine has") }
    end
  end

  # Binaries before skills: a source's `install:` line may be one of them, and
  # `bt setup skills` cannot run on a machine that has no `bt`.
  describe "a bare install" do
    let(:config) do
      { "agents" => [{ "name" => "definitely-not-an-agent", "installer" => "echo AGENT-RAN" }],
        "executables" => [{ "name" => "definitely-not-a-binary", "installer" => "echo EXE-RAN" }], "sources" => [] }
    end

    before { sources.install }

    it("installs agents, then executables, then the sources") { expect(output).to match(%r{AGENT-RAN.*EXE-RAN.*resources/skills}m) }

    describe "when an entry is already here" do
      let(:config) { { "agents" => [{ "name" => "sh", "installer" => "echo SHOULD-NOT-RUN", "update" => "echo NOR-THIS" }], "sources" => [] } }

      it("leaves it alone, and never updates") { expect(output).not_to match(/SHOULD-NOT-RUN|NOR-THIS/) }
    end
  end

  describe "--no-executables" do
    let(:config) do
      { "agents" => [{ "name" => "definitely-not-an-agent", "installer" => "echo AGENT-RAN" }],
        "executables" => [{ "name" => "definitely-not-a-binary", "installer" => "echo EXE-RAN" }], "sources" => [] }
    end

    describe "on a bare install" do
      before { sources.install(executables: false) }

      it("runs no installer") { expect(output).not_to match(/AGENT-RAN|EXE-RAN/) }
      it { expect(output).to include("--no-executables: agents: and executables: left alone") }
    end

    describe "on a verb" do
      it { expect { sources.tools("executables", "install", executables: false) }.to raise_error(Agent::Sync::ConfigError, /--no-executables forbids/) }
      it { expect { sources.tools("agents", "update", executables: false) }.to raise_error(Agent::Sync::ConfigError, /--no-executables forbids/) }
    end

    describe "on a verb whose block is empty" do
      let(:config) { { "agents" => agents } }

      it { expect { sources.tools("executables", "install", executables: false) }.to raise_error(Agent::Sync::ConfigError, /--no-executables forbids/) }
    end
  end

  describe "a block or verb nothing implements" do
    it { expect { sources.tools("plugins") }.to raise_error(Agent::Sync::UsageError, /unknown block "plugins"/) }
    it { expect { sources.tools("agents", "remove") }.to raise_error(Agent::Sync::UsageError, /unknown verb "remove"/) }
  end
end
