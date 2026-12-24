# frozen_string_literal: true

require 'lint_roller'
require 'pathname'
require_relative 'version'

module RuboCop
  module RailsCQRS
    class Plugin < LintRoller::Plugin
      def about
        LintRoller::About.new(
          name: 'rubocop-rails-cqrs',
          version: VERSION,
          homepage: 'https://github.com/se4weed/rubocop-rails-cqrs',
          description: 'RuboCop cops for CQRS in Rails controllers'
        )
      end

      def supported?(context)
        context.engine == :rubocop
      end

      def rules(_context)
        LintRoller::Rules.new(
          type: :path,
          config_format: :rubocop,
          value: Pathname.new(__dir__).join('../../../config/default.yml')
        )
      end
    end
  end
end
