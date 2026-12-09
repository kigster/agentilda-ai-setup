# frozen_string_literal: true

module Agent
  module Sync
    class Sources
      # A filter value from configuration.yml, compiled.
      #
      # `/re/` and `/re/i` both work, and so does a bare `re`. The slashes are
      # there so the value reads as a regular expression to a human, not
      # because Ruby needs them in order to parse one.
      module Pattern
        # @return [Regexp] a value written between slashes, with optional flags
        SLASHED = %r{\A/(?<body>.*)/(?<flags>[imx]*)\z}m

        # @return [Hash{String => Integer}] the flags a slashed value may carry
        FLAGS = { "i" => Regexp::IGNORECASE, "m" => Regexp::MULTILINE, "x" => Regexp::EXTENDED }.freeze

        module_function

        # @param value [String, nil] the raw YAML value
        # @param name [String] source name, for the failure message
        # @param key [String] which key this is, for the failure message
        # @return [Regexp, nil] nil when the key had no value
        # @raise [ConfigError] when the value is not a string or does not compile
        def compile(value, name, key)
          return nil if value.nil?
          raise ConfigError, "#{name}: #{key} must be a string such as /foo|bar/, got #{value.inspect}" unless value.is_a?(String)

          match = SLASHED.match(value)
          options = (match ? match[:flags] : "").chars.sum { FLAGS.fetch(it) }
          Regexp.new(match ? match[:body] : value, options)
        rescue RegexpError => e
          raise ConfigError, "#{name}: #{key} is not a valid regular expression: #{e.message}"
        end
      end
    end
  end
end
