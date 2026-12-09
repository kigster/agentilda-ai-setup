# frozen_string_literal: true

require "fileutils"
require "json"

module Agent
  module Sync
    class Sources
      # The record of what this installer put where: every path it linked or
      # copied, and the owner it did that for. Only the record knows which of
      # today's leftovers this installer is entitled to take back.
      class Manifest
        # @param file [String] manifest.json
        # @return [Manifest] what the file says, or an empty record when it is missing or unreadable
        def self.load(file)
          new(file, File.file?(file) ? JSON.parse(File.read(file)) : {})
        rescue JSON::ParserError
          new(file, {})
        end

        # @param file [String] where {#save} writes
        # @param data [Hash] the parsed manifest
        def initialize(file, data = {})
          @file = file
          @data = data
        end

        # @return [Hash{String => String}] dest => owner
        def paths = data.fetch("paths", {})

        # @param dest [String]
        # @return [String, nil] who installed it
        def owner(dest) = paths[dest]

        # @param dest [String]
        # @param owner [String]
        # @return [void]
        def record(dest, owner) = (data["paths"] ||= {})[dest] = owner

        # @param dest [String]
        # @return [void]
        def forget(dest) = data["paths"]&.delete(dest)

        # @return [Hash{String => Integer}] owner => how many paths it holds
        def owners = paths.values.tally

        # @return [Manifest] an empty record that saves to the same file
        def fresh = self.class.new(file)

        # @return [void]
        def save
          FileUtils.mkdir_p(File.dirname(file))
          File.write(file, JSON.pretty_generate(data))
        end

        private

        # @return [String]
        attr_reader :file

        # @return [Hash]
        attr_reader :data
      end
    end
  end
end
