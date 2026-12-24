# frozen_string_literal: true

require_relative 'lib/rubocop/rails_cqrs/version'

Gem::Specification.new do |spec|
  spec.name = 'rubocop-rails-cqrs'
  spec.version = RuboCop::RailsCQRS::VERSION
  spec.authors = ['se4weed']
  spec.summary = 'RuboCop cops for CQRS in Rails controllers'
  spec.description = 'Flags explicit transactions and direct access to multiple models in Rails controllers.'
  spec.homepage = 'https://github.com/se4weed/rubocop-rails-cqrs'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 2.7'
  spec.files = Dir.glob(['config/default.yml', 'lib/**/*.rb', 'README*.md', 'LICENSE*'], base: __dir__).sort
  spec.require_paths = ['lib']

  spec.metadata = {
    'source_code_uri' => spec.homepage,
    'default_lint_roller_plugin' => 'RuboCop::RailsCQRS::Plugin'
  }

  spec.add_dependency 'lint_roller', '~> 1.1'
  spec.add_dependency 'rubocop', '>= 1.72', '< 2'
end
