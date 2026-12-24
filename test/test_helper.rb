# frozen_string_literal: true

require 'minitest/autorun'
require 'rubocop'
require 'tmpdir'
require 'fileutils'
require 'json'

class RuboCopTest < Minitest::Test
  CONFIG = File.expand_path('../.rubocop-cqrs.yml', __dir__)

  private

  def offense_lines(source, **options)
    offenses(source, **options).map { |offense| offense.dig('location', 'line') }
  end

  def offenses(source, file: 'controllers/admin/posts_controller.rb', config: '')
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        prepare_project(config)
        path = "app/#{file}"
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, source)
        inspect_file(path)
      end
    end
  end

  def prepare_project(config)
    FileUtils.cp(CONFIG, '.')
    FileUtils.cp_r(File.join(File.dirname(CONFIG), 'lib'), '.')
    File.write('.rubocop.yml', "inherit_from: .rubocop-cqrs.yml\n#{config}")
  end

  def inspect_file(path)
    cop = self.class::COP_NAME
    output, errors = capture_io do
      status = RuboCop::CLI.new.run(%W[--only #{cop} --cache false --format json #{path}])
      assert_includes [0, 1], status
    end
    refute_includes errors, 'occurred while'
    offenses = JSON.parse(output).fetch('files').first.fetch('offenses')
    offenses.each { |offense| assert_equal cop, offense.fetch('cop_name') }
    offenses
  end
end
