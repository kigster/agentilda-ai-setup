# frozen_string_literal: true

require_relative "lib/agent/sync/version"

Gem::Specification.new do |spec|
  spec.name = "agent-sync"
  spec.version = Agent::Sync::VERSION
  spec.authors = ["Konstantin Gredeskoul"]
  spec.email = ["kigster@gmail.com"]

  spec.summary = "Keep a development laptop/machine's coding agents, skills and plugins and tools in sync with your configuration file."
  spec.description = "agent-sync (also nsync) reads one configuration file and installs the coding " \
                     "agents, executables, skills, plugins and commands it lists into ~/.agents, then " \
                     "links them into ~/.claude. It also ships pr-review-labels, which applies the " \
                     "emoji-review verdict labels to a GitHub pull request."

  spec.homepage = "https://github.com/kigster/agent-sync"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.0"
  spec.metadata["allowed_push_host"] = "https://rubygems.org"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["rubygems_mfa_required"] = "true"

  # Only what runs or gets installed: the library, the executables, and
  # resources/, which holds everything copied into ~/.agents.
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).select do |f|
      f.start_with?("lib/", "exe/", "resources/") || %w[README.md LICENSE.txt CHANGELOG.md].include?(f)
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency "dry-cli", "~> 1.4"
  spec.add_dependency "dry-cli-autocomplete", "~> 0.6"
  spec.add_dependency "dry-cli-help", "~> 0.6"
  spec.add_dependency "dry-cli-ui", "~> 0.7"
  spec.add_dependency "json_schemer", "~> 2.5"
  spec.add_dependency "zeitwerk", "~> 2.8"
end
