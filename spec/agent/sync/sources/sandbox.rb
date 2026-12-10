# frozen_string_literal: true

require "fileutils"
require "open3"
require "shellwords"
require "stringio"
require "tmpdir"
require "yaml"

# A throwaway home, work directory and gem resources for one example, with
# real git repositories on disk to clone from. Nothing here reaches the
# network, and nothing fakes the filesystem.
#
# The reporter and every shelled-out installer write to one log file, opened
# for append and unbuffered, so `output` reads back what a terminal would have
# shown, in the order it happened.
RSpec.shared_context "with a sources sandbox" do
  let(:tmp) { File.realpath(Dir.mktmpdir("sources")) }
  let(:home) { File.join(tmp, "home") }
  let(:paths) do
    Agent::Sync::Paths.new(resources: File.join(tmp, "resources"), work: File.join(home, ".local", "share", "agent-sync"),
                           agents: File.join(home, ".agents"), claude: File.join(home, ".claude"), home:)
  end
  let(:log) { File.new(File.join(tmp, "output.log"), "a").tap { it.sync = true } }
  let(:reporter) { Agent::Sync::Reporter.new(err: log, color: false) }
  let(:runner) { Agent::Sync::Sources::Runner.new(out: log) }
  let(:input) { StringIO.new }
  let(:local_config) { File.join(paths.work, "configuration.yml") }
  # The whole configuration document, written to the work directory's own
  # file before each example; nil writes nothing.
  let(:config) { nil }

  before do
    FileUtils.mkdir_p(home)
    write_yaml(local_config, config) if config
  end

  after do
    log.close
    FileUtils.rm_rf(tmp)
  end

  # @return [String] everything reported, and everything installers printed, so far
  def output = File.read(log.path)

  # Runs a call expected to end in InstallerFailed, so an example can read
  # what it reported on the way.
  #
  # @return [void]
  def despite_failures
    yield
  rescue Agent::Sync::Sources::InstallerFailed
    nil
  end

  # @return [Array<String>] what is linked into skills/
  def installed_skills = children(paths.skills)

  # @return [Array<String>] what is copied into plugins/
  def installed_plugins = children(paths.plugins)

  # @param dir [String]
  # @return [Array<String>]
  def children(dir) = File.directory?(dir) ? Dir.children(dir).sort : []

  # @param path [String]
  # @param doc [Hash]
  # @return [void]
  def write_yaml(path, doc)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, YAML.dump(doc))
  end

  # @param skills [Array<String>] skill directories, relative to `under`
  # @param under [String] the directory inside the repository holding them
  # @param name [String] the repository's directory under tmp
  # @return [String] a committed git repository holding one SKILL.md per skill
  def upstream(skills, under: "skills", name: "up")
    File.join(tmp, name).tap do |dir|
      skills.each { write_skill(File.join(dir, under, it)) }
      FileUtils.mkdir_p(dir)
      commit(dir)
    end
  end

  # @param names [Array<String>] one bundle per name, each with a skill of its own
  # @param under [String] the directory inside the repository holding the bundles
  # @return [String] the repository
  def marketplace(names, under: "plugins")
    File.join(tmp, "market").tap do |dir|
      names.each { write_bundle(File.join(dir, under, it)) }
      commit(dir)
    end
  end

  # @param dir [String]
  # @return [void]
  def write_skill(dir)
    FileUtils.mkdir_p(dir)
    File.write(File.join(dir, "SKILL.md"), "---\nname: #{File.basename(dir)}\n---\n")
  end

  # @param dir [String] the bundle directory
  # @return [void]
  def write_bundle(dir)
    write_skill(File.join(dir, "skills", "#{File.basename(dir)}-skill"))
    File.write(File.join(dir, "plugin.json"), "{}")
  end

  # gpgsign off explicitly: a machine that signs every commit cannot sign this
  # one, and the suite would fail on whose laptop it ran rather than on
  # anything the installer did.
  #
  # @param dir [String]
  # @return [void]
  def commit(dir)
    git(dir, "init", "-q", "-b", "main")
    git(dir, "add", "-A")
    git(dir, "-c", "user.email=alan.turing@manchester.edu", "-c", "user.name=Alan Turing",
        "-c", "commit.gpgsign=false", "commit", "-qm", "seed", "--allow-empty")
  end

  # @param dir [String]
  # @param args [Array<String>]
  # @return [void]
  def git(dir, *args)
    _out, err, status = Open3.capture3("git", "-C", dir, *args)
    raise "git #{args.first} failed: #{err}" unless status.success?
  end

  # A `type: command` source runs a real command, so the suite needs one. This
  # writes what `npx skills add` writes, without npm and without the network:
  # skills under `<root>/skills/<name>` and bundles under `<root>/plugins/<name>`,
  # relative to whatever directory it runs in. A shell script rather than Ruby,
  # because a Ruby boot per run is most of what made the old suite slow.
  #
  # @param name [String] the executable's filename, so two sources can differ
  # @param skills [Array<String>]
  # @param plugins [Array<String>] each bundle gets one skill of its own inside
  # @param tally [String, nil] a file to append a byte to per invocation
  # @param fail_with [Integer, nil] exit non-zero instead of writing anything
  # @param root [String] `.claude` like `npx skills add`, `.agents` like `bt setup skills`
  # @param at_git_root [Boolean] stand in for an installer with a --local flag,
  #   which finds "the current repo" by walking up for a .git and writes there
  # @return [String] the command line to put in `install:`
  def installer(name: "fake-installer", skills: [], plugins: [], tally: nil, fail_with: nil, root: ".claude", at_git_root: false)
    lines = ["#!/bin/sh"]
    lines << 'cd "$(git rev-parse --show-toplevel)" || exit 9' if at_git_root
    lines << "printf x >> #{tally.shellescape}" if tally
    lines << "echo 'the registry said no' >&2" << "exit #{fail_with}" if fail_with
    skills.each { lines << skill_line(File.join(root, "skills", it)) }
    plugins.each do |plugin|
      bundle = File.join(root, "plugins", plugin)
      lines << skill_line(File.join(bundle, "skills", "#{plugin}-skill")) << "echo '{}' > #{bundle}/plugin.json"
    end
    File.join(tmp, name).tap do |script|
      File.write(script, "#{lines.join("\n")}\n")
      File.chmod(0o755, script)
    end
  end

  # @param dir [String]
  # @return [String] a shell line that writes a skill there
  def skill_line(dir) = "mkdir -p #{dir} && echo 'name: #{File.basename(dir)}' > #{dir}/SKILL.md"
end
