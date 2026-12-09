# frozen_string_literal: true

RSpec.describe Agent::Sync::Sources::Runner do
  subject(:runner) { described_class.new(env: { "PATH" => "/usr/bin:/bin" }) }

  its(:path) { is_expected.to eq("/usr/bin:/bin") }

  it { expect(runner.capture("echo", "hi").first).to eq("hi\n") }
  it { expect(runner.capture("pwd", chdir: "/").first).to eq("/\n") }
  it { expect(runner.shell("exit 3").exitstatus).to eq(3) }
  it { expect(runner.shell("echo quiet", quiet: true)).to be_success }
  it { expect(runner.run("true")).to be(true) }
  it { expect { runner.capture("definitely-not-a-command") }.to raise_error(Errno::ENOENT) }
end
