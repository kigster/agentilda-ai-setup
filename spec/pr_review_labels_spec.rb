# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "rspec/its"
require "shellwords"
require "tmpdir"

# What one run of the script left behind.
PrReviewLabelsRun = Struct.new(:out, :err, :code)

# Every label the script knows, for a repository that already has them all.
LABEL_NAMES = %w[review-in-progress review-approved review-passed review-ok-not-perfect review-rejected
                 review-opsec-ok review-opsec-issue low-risk-ai-mergeable human-should-merge-this].freeze

# `exe/pr-review-labels` is a standalone executable, so it is tested the way
# it is used: run as a process, against a fake `gh` first on PATH. The fake keeps
# the repository's and the pull request's labels in a JSON file, applies the
# label commands to them, and records every call, so each example can read back
# what the script did. Nothing here reaches GitHub.
RSpec.describe "exe/pr-review-labels" do
  subject(:result) { invoke(*argv) }

  let(:script) { File.expand_path("../exe/pr-review-labels", __dir__) }
  let(:url) { "https://github.com/acme/widgets/pull/7" }
  let(:repo_labels) { [] }
  let(:pr_labels) { [] }
  let(:gh_fails) { false }
  let(:gh_garbage) { false }
  let(:edits) { state["calls"].count { |c| c["args"].first(2) == %w[pr edit] } }
  let(:ruby) { RbConfig.ruby }
  let(:extra_env) { {} }
  let(:tmp) { Dir.mktmpdir("pr-review-labels") }
  let(:state_path) { File.join(tmp, "state.json") }
  let(:state) { JSON.parse(File.read(state_path)) }
  let(:labels_after) { state["pr"] }
  let(:created) { state["calls"].select { |c| c["args"].first(2) == %w[label create] }.map { |c| c["args"] } }

  # A fake gh that understands the four commands the script runs.
  let(:fake_gh) do
    <<~RUBY
      #!#{RbConfig.ruby}
      require "json"
      path = ENV.fetch("FAKE_GH_STATE")
      state = JSON.parse(File.read(path))
      state["calls"] << {"args" => ARGV, "gh_token" => ENV.key?("GH_TOKEN")}
      File.write(path, JSON.dump(state))
      if state["fail"]
        $stderr.puts "HTTP 401: Bad credentials"
        exit 1
      end
      if state["garbage"]
        puts "<html>rate limited</html>"
        exit 0
      end
      case ARGV.first(2)
      when %w[label list] then puts JSON.dump(state["repo"].map { |n| {"name" => n} })
      when %w[pr view] then puts JSON.dump("labels" => state["pr"].map { |n| {"name" => n} })
      when %w[label create] then state["repo"] << ARGV[2]
      when %w[pr edit]
        ARGV.each_cons(2) do |flag, value|
          state["pr"] << value if flag == "--add-label"
          state["pr"].delete(value) if flag == "--remove-label"
        end
      else
        $stderr.puts "fake gh: unexpected \#{ARGV.inspect}"
        exit 3
      end
      File.write(path, JSON.dump(state))
    RUBY
  end

  before do
    FileUtils.mkdir_p(File.join(tmp, "bin"))
    File.write(File.join(tmp, "bin", "gh"), fake_gh)
    File.chmod(0o755, File.join(tmp, "bin", "gh"))
    File.write(state_path, JSON.dump("repo" => repo_labels, "pr" => pr_labels, "calls" => [], "fail" => gh_fails,
                                     "garbage" => gh_garbage))
  end

  after { FileUtils.rm_rf(tmp) }

  # Bundler's variables are cleared: the script never runs under `bundle exec`,
  # and RUBYOPT=-rbundler/setup would break /usr/bin/ruby outright.
  #
  # @param args [Array<String>] the script's arguments
  # @return [PrReviewLabelsRun]
  def invoke(*)
    unbundled = %w[RUBYOPT RUBYLIB BUNDLE_GEMFILE BUNDLE_BIN_PATH BUNDLER_SETUP BUNDLER_VERSION GEM_HOME GEM_PATH]
                .map { |name| [name, nil] }.to_h
    env = unbundled.merge("PATH" => "#{tmp}/bin:#{ENV.fetch("PATH")}", "FAKE_GH_STATE" => state_path).merge(extra_env)
    out, err, status = Open3.capture3(env, ruby, script, *)
    PrReviewLabelsRun.new(out: out, err: err, code: status.exitstatus)
  end

  context "when a review starts on a pull request in a repository without the label" do
    let(:argv) { [url, "start"] }

    before { result }

    its(:code) { is_expected.to eq(0) }
    its(:out) { is_expected.to eq("review-in-progress\n") }

    it "creates the label with its colour and description" do
      expect(created).to eq([["label", "create", "review-in-progress", "--repo", "acme/widgets", "--color", "FFBE20",
                              "--description", "A reviewer has started and has not reached a verdict yet"]])
    end

    it { expect(labels_after).to eq(["review-in-progress"]) }
  end

  context "when the verdict replaces the review in progress" do
    let(:argv) { [url, "verdict", "passed"] }
    let(:repo_labels) { ["review-in-progress", "review-passed", "ready for merge", "needs-docs", "review-opsec-ok"] }
    let(:pr_labels) { ["review-in-progress", "ready for merge", "needs-docs", "review-opsec-ok"] }

    before { result }

    its(:code) { is_expected.to eq(0) }

    it "swaps in the verdict and clears the old ready-for-merge label" do
      expect(labels_after).to contain_exactly("review-passed", "needs-docs", "review-opsec-ok")
    end

    it("creates no label the repository already has") { expect(created).to be_empty }
  end

  context "when the security pass finds a hole" do
    let(:argv) { [url, "opsec", "issue"] }
    let(:repo_labels) { ["review-opsec-ok", "review-approved"] }
    let(:pr_labels) { ["review-opsec-ok", "review-approved"] }

    before { result }

    it "replaces the opsec label and leaves the verdict alone" do
      expect(labels_after).to contain_exactly("review-opsec-issue", "review-approved")
    end

    it { expect(created.map { |args| args[2] }).to eq(["review-opsec-issue"]) }
  end

  context "when the risk call says a human should merge" do
    let(:argv) { [url, "risk", "human"] }
    let(:pr_labels) { ["low-risk-ai-mergeable", "review-rejected"] }
    let(:repo_labels) { pr_labels }

    before { result }

    it { expect(labels_after).to contain_exactly("human-should-merge-this", "review-rejected") }
  end

  # Another reviewer's block must survive a second review: the rule that a
  # rejected pull request never merges depends on it.
  context "when another review already rejected the pull request" do
    let(:pr_labels) { ["review-rejected", "review-opsec-issue"] }
    let(:repo_labels) { LABEL_NAMES }

    before { result }

    context "and a second review starts" do
      let(:argv) { [url, "start"] }

      its(:code) { is_expected.to eq(0) }
      it("keeps the block beside it") { expect(labels_after).to contain_exactly("review-in-progress", "review-rejected", "review-opsec-issue") }
    end

    context "and the second review passes it" do
      let(:argv) { [url, "verdict", "passed"] }

      its(:code) { is_expected.to eq(3) }
      its(:err) { is_expected.to include("review-rejected is on the pull request", "--clear-blocking") }
      it("changes no label") { expect([edits, labels_after]).to eq([0, pr_labels]) }
    end

    context "and the security pass now finds nothing" do
      let(:argv) { [url, "opsec", "ok"] }

      its(:code) { is_expected.to eq(3) }
      its(:err) { is_expected.to include("review-opsec-issue is on the pull request") }
    end

    context "and the reviewer who rejected it lifts the block with --clear-blocking" do
      let(:argv) { ["--clear-blocking", url, "verdict", "passed"] }

      its(:code) { is_expected.to eq(0) }
      it { expect(labels_after).to contain_exactly("review-passed", "review-opsec-issue") }
    end
  end

  context "when a rejection replaces the old do-not-merge label" do
    let(:argv) { [url, "verdict", "rejected"] }
    let(:pr_labels) { ["do not merge"] }
    let(:repo_labels) { LABEL_NAMES }

    before { result }

    its(:code) { is_expected.to eq(0) }
    it("needs no flag, since the pull request stays blocked") { expect(labels_after).to eq(["review-rejected"]) }
  end

  context "with --dry-run" do
    let(:argv) { ["-n", url, "verdict", "rejected"] }
    let(:pr_labels) { ["review-in-progress"] }

    before { result }

    its(:code) { is_expected.to eq(0) }

    it "prints the commands that would change labels, each one ready to paste into a shell" do
      expect(result.out.lines.map { |line| Shellwords.split(line) }).to eq([
                                                                             ["gh", "label", "create", "review-rejected", "--repo", "acme/widgets", "--color", "b60205",
                                                                              "--description", "The review has an open 🔴, 🛑 or 🚫"],
                                                                             %w[gh pr edit 7 --repo acme/widgets --add-label review-rejected --remove-label review-in-progress]
                                                                           ])
    end

    it "changes nothing" do
      expect([labels_after, state["repo"]]).to eq([["review-in-progress"], []])
    end
  end

  context "with show" do
    let(:argv) { [url, "show"] }
    let(:pr_labels) { ["review-approved", "needs-docs"] }

    its(:code) { is_expected.to eq(0) }
    its(:out) { is_expected.to eq("review-approved\nneeds-docs\n") }
  end

  context "with --help" do
    let(:argv) { ["--help"] }

    its(:code) { is_expected.to eq(0) }
    its(:out) { is_expected.to include("Usage: pr-review-labels [-n] <pr-url> start") }
  end

  context "with a URL that is not a pull request" do
    let(:argv) { ["https://github.com/acme/widgets/issues/7", "start"] }

    its(:code) { is_expected.to eq(2) }
    its(:err) { is_expected.to include("not a pull request URL", "Usage:") }
  end

  context "with a pull request URL that has a tab or query after the number" do
    let(:argv) { ["#{url}/files?w=1", "start"] }

    its(:code) { is_expected.to eq(0) }
  end

  context "with junk run onto the pull request number" do
    let(:argv) { ["#{url}junk", "start"] }

    its(:code) { is_expected.to eq(2) }
    its(:err) { is_expected.to include("not a pull request URL") }
  end

  context "with an unknown verdict" do
    let(:argv) { [url, "verdict", "maybe"] }

    before { result }

    its(:code) { is_expected.to eq(2) }
    its(:err) { is_expected.to include("unknown command: verdict maybe") }
    it("fails before calling gh") { expect(state["calls"]).to be_empty }
  end

  context "with missing arguments" do
    let(:argv) { [url] }

    its(:code) { is_expected.to eq(2) }
    its(:err) { is_expected.to include("missing arguments") }
  end

  context "when gh fails" do
    let(:argv) { [url, "start"] }
    let(:gh_fails) { true }

    its(:code) { is_expected.to eq(1) }
    its(:err) { is_expected.to include("gh pr view failed: HTTP 401: Bad credentials") }
  end

  context "when gh prints something that is not JSON" do
    let(:argv) { [url, "start"] }
    let(:gh_garbage) { true }

    its(:code) { is_expected.to eq(1) }
    its(:err) { is_expected.to start_with("pr-review-labels: gh printed something that is not JSON") }
  end

  context "when gh is not installed" do
    let(:argv) { [url, "start"] }
    let(:extra_env) { { "PATH" => File.join(tmp, "nowhere") } }

    its(:code) { is_expected.to eq(1) }
    its(:err) { is_expected.to include("gh is not on PATH") }
  end

  context "with a stale GH_TOKEN in the environment" do
    let(:argv) { [url, "start"] }
    let(:extra_env) { { "GH_TOKEN" => "stale" } }

    before { result }

    it("never hands it to gh") { expect(state["calls"].map { |c| c["gh_token"] }.uniq).to eq([false]) }
  end

  {
    %w[start] => "review-in-progress",
    %w[verdict approved] => "review-approved",
    %w[verdict passed] => "review-passed",
    %w[verdict ok-not-perfect] => "review-ok-not-perfect",
    %w[verdict rejected] => "review-rejected",
    %w[opsec ok] => "review-opsec-ok",
    %w[opsec issue] => "review-opsec-issue",
    %w[risk low] => "low-risk-ai-mergeable",
    %w[risk human] => "human-should-merge-this"
  }.each do |command, label|
    context "with #{command.join(" ")} on an unlabelled pull request" do
      let(:argv) { [url, *command] }

      before { result }

      it("puts on #{label}") { expect([result.code, labels_after]).to eq([0, [label]]) }
    end
  end

  context "on macOS's system Ruby", if: File.executable?("/usr/bin/ruby") do
    let(:argv) { [url, "verdict", "approved"] }
    let(:ruby) { "/usr/bin/ruby" }

    before { result }

    its(:code) { is_expected.to eq(0) }
    it { expect(labels_after).to eq(["review-approved"]) }
  end
end
