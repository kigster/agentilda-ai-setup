# frozen_string_literal: true

RSpec.describe Agent::Sync::CLI, type: :aruba do
  subject(:command) { last_command_started }

  before { run_command_and_stop(argv, fail_on_error: false) }

  describe "with no arguments" do
    let(:argv) { "agent-sync" }

    it { is_expected.to have_exit_status(0) }
    it { is_expected.to have_output(/COMMANDS/) }
  end

  describe "version" do
    let(:argv) { "agent-sync version" }

    it { is_expected.to have_output(/#{Regexp.escape(Agent::Sync::VERSION)}/) }
  end

  describe "an unknown command" do
    let(:argv) { "agent-sync frobnicate" }

    it { is_expected.not_to have_exit_status(0) }
  end
end
