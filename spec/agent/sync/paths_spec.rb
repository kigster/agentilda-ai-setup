# frozen_string_literal: true

require "fileutils"
require "tmpdir"

RSpec.describe Agent::Sync::Paths do
  subject(:paths) { described_class.default(env:, home:) }

  let(:home) { Dir.mktmpdir("paths-home-") }
  let(:env) { {} }

  after { FileUtils.rm_rf(home) }

  matcher :be_an_existing_file do
    match { File.file?(it) }
  end

  its(:work) { is_expected.to eq(File.join(home, ".local", "share", "agent-sync")) }
  its(:agents) { is_expected.to eq(File.join(home, ".agents")) }
  its(:claude) { is_expected.to eq(File.join(home, ".claude")) }
  its(:staging) { is_expected.to eq(File.join(paths.work, ".sources")) }
  its(:skills) { is_expected.to eq(File.join(paths.work, "skills")) }
  its(:plugins) { is_expected.to eq(File.join(paths.work, "plugins")) }
  its(:skills_source) { is_expected.to end_with("resources/skills") }
  its(:example_config) { is_expected.to be_an_existing_file }
  its(:config_schema) { is_expected.to be_an_existing_file }
  its(:config_file) { is_expected.to eq(paths.home_config) }

  describe "when the environment overrides every directory" do
    let(:env) do
      { "AGENT_SYNC_ROOT" => "/w", "AGENTS_DIR" => "/a", "CLAUDE_DIR" => "/c", "AGENT_SYNC_RESOURCES" => "/r" }
    end

    its(:work) { is_expected.to eq("/w") }
    its(:agents) { is_expected.to eq("/a") }
    its(:claude) { is_expected.to eq("/c") }
    its(:resources) { is_expected.to eq("/r") }
  end

  describe "when only the legacy home configuration exists" do
    let!(:legacy) { File.join(home, ".openlanes-configuration.yml").tap { File.write(it, "sources: []\n") } }

    its(:config_file) { is_expected.to eq(legacy) }
  end

  describe "when only the work-dir configuration exists" do
    let!(:fallback) do
      File.join(home, ".local", "share", "agent-sync", "configuration.yml").tap do |file|
        FileUtils.mkdir_p(File.dirname(file))
        File.write(file, "sources: []\n")
      end
    end

    its(:config_file) { is_expected.to eq(fallback) }
  end
end
