# frozen_string_literal: true

require_relative "lib/agent/sync/version"

Gem::Specification.new do |spec|
  spec.name = "agent-sync"
  spec.version = Agent::Sync::VERSION
  spec.authors = ["Konstantin Gredeskoul"]
  spec.email = ["kigster@gmail.com"]

  spec.summary = "Keep a development laptop/machine's coding agents, skills and plugins and tools in sync with your configuration file."
  spec.description = "agent-sync installs `install-sources`, which reads configuration.yml and clones, " \
                     "filters and links the skills, plugins, coding agents and executables it lists; " \
                     "`agent-sync-config`, which moves that configuration under $HOME and validates each " \
                     "edit; and `pr-review-labels`, which applies the emoji-review verdict labels to a " \
                     "GitHub pull request."

  spec.homepage = "https://github.com/kigster/agent-sync"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"
  spec.metadata["allowed_push_host"] = "https://rubygems.org"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["rubygems_mfa_required"] = "true"

  # Only what the executables need at run time: the library, the executables,
  # and the configuration template and
  # schema install-sources seeds and checks against.
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).select do |f|
      f.start_with?("lib/", "exe/") ||
        %w[README.md LICENSE.txt configuration.example.yml configuration.schema.json].include?(f)
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]
end
