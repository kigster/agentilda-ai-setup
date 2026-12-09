# frozen_string_literal: true

require "stringio"

RSpec.describe Agent::Sync::Launcher do
  subject(:status) { launcher.send(:run) }

  let(:launcher) { described_class.new(argv, StringIO.new, stdout, stderr, kernel) }
  let(:argv) { ["version"] }
  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }
  let(:kernel) { class_double(Kernel, exit: nil) }
  let(:command) { instance_double(Dry::CLI) }

  describe "#execute!" do
    before { launcher.execute! }

    it { expect(kernel).to have_received(:exit).with(0) }
  end

  describe "when the command raises an agent-sync error" do
    before do
      allow(Dry::CLI).to receive(:new).and_return(command)
      allow(command).to receive(:call).and_raise(Agent::Sync::ConfigError, "no configuration")
    end

    it { is_expected.to eq(78) }
    it { expect { status }.to change(stderr, :string).to("agent-sync: no configuration\n") }
  end

  describe "when the command raises anything else" do
    before do
      allow(Dry::CLI).to receive(:new).and_return(command)
      allow(command).to receive(:call).and_raise(ArgumentError, "bad")
    end

    it { is_expected.to eq(1) }
    it { expect { status }.to change(stderr, :string).to("agent-sync: bad\n") }

    describe "with --verbose" do
      let(:argv) { ["install", "--verbose"] }

      it { expect { status }.to change(stderr, :string).to(/launcher_spec/) }
    end
  end

  describe "while the command runs" do
    let(:stdin) { StringIO.new("y\n") }
    let(:launcher) { described_class.new(argv, stdin, stdout, stderr, kernel) }
    let(:seen) { [] }

    before do
      allow(Dry::CLI).to receive(:new).and_return(command)
      allow(command).to receive(:call) { seen << $stdin }
      status
    end

    it { expect(seen).to eq([stdin]) }
    it { expect($stdin).not_to be(stdin) }
  end

  describe "when the user interrupts" do
    before do
      allow(Dry::CLI).to receive(:new).and_return(command)
      allow(command).to receive(:call).and_raise(Interrupt)
    end

    it { is_expected.to eq(130) }
  end

  describe "the error exit codes" do
    subject { [Agent::Sync::Error, Agent::Sync::UsageError, Agent::Sync::Interrupted].map { it.new.exit_code } }

    it { is_expected.to eq([1, 64, 130]) }
  end
end
