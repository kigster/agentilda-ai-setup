# frozen_string_literal: true

# The agent-sync gem. Requiring this file loads nothing else: each component
# is autoloaded on first use, because each executable needs only its own, and
# install-sources resolves its paths and reads the configuration's location
# the moment it loads.
module Agent
  # Facade for install-sources and agent-sync-config. pr-review-labels stays
  # one self-contained file in exe/, because bin/install copies it alone into
  # ~/.agents/bin, where it runs under macOS's Ruby 2.6.
  module Sync
    autoload :VERSION, File.expand_path("sync/version", __dir__)
    autoload :InstallSources, File.expand_path("sync/install_sources", __dir__)
    autoload :Config, File.expand_path("sync/config", __dir__)
  end
end
