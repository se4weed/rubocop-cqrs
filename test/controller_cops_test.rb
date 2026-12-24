# frozen_string_literal: true

require 'minitest/autorun'
require 'rubocop'
require 'tmpdir'
require 'fileutils'
require 'json'

class ControllerCopsTest < Minitest::Test
  CONFIG = File.expand_path('../.rubocop-cqrs.yml', __dir__)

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
    output, errors = capture_io do
      status = RuboCop::CLI.new.run(%W[--only CQRS --cache false --format json #{path}])
      assert_includes [0, 1], status
    end
    refute_includes errors, 'occurred while'
    JSON.parse(output).fetch('files').first.fetch('offenses').map do |offense|
      cop_name = offense.fetch('cop_name')
      assert_equal 'error', offense.fetch('severity') if cop_name == 'CQRS/MultipleControllerModels'
      [cop_name, offense.dig('location', 'line')]
    end
  end

  def test_transactions
    assert_equal [1, 2, 3, 4].map { |n| ['CQRS/ControllerTransaction', n] }, offenses(<<~RUBY)
      ActiveRecord::Base.transaction do end
      transaction { save }
      application_record&.transaction { save }
      Post.transaction(requires_new: true) { save }
    RUBY
  end

  def test_independent_roots
    assert_equal [['CQRS/MultipleControllerModels', 4], ['CQRS/MultipleControllerModels', 6]], offenses(<<~RUBY)
      def index
        ::Post.joins(:user).where(active: true)
        Post.find(2)
        items.each { Admin::User.find_by(id: _1) }
        Admin::User.count
        Comment&.create!(params)
      end
    RUBY
  end

  def test_creating_distinct_models_without_a_transaction
    expected = [3, 4].map { |line| ['CQRS/MultipleControllerModels', line] }
    assert_equal expected, offenses(<<~RUBY)
      def create
        Order.create!(order_params)
        Item.create!(item_params)
        Shipment.new(shipment_params).save!
      end
    RUBY
  end

  def test_counts_a_constructor_followed_by_a_write
    assert_equal [['CQRS/MultipleControllerModels', 5]], offenses(<<~RUBY)
      def update
        item = Item.find(params.expect(:id))
        item.update!(attr)
        Notifier.new(message: 'The item was updated').send!
        ItemLogger.new(item: item, action: :update).create!
      end

      def publish
        Item.find(params.expect(:id))
        Item.update!(attr)
        Notifier.new(message: 'The item was published').send!
      end
    RUBY
  end

  def test_associations_and_separate_methods
    assert_empty offenses(<<~RUBY)
      def index
        Post.preload(:comments).eager_load(:user).includes(:tags)
        Post.left_joins(:author).left_outer_joins(:tags)
        Post.joins(Comment.where(visible: true).arel.join_sources)
        ListPostsQuery.call
        PublishCommand.new.call
      end

      def show
        User.find(params[:id])
      end
    RUBY
  end

  def test_join_does_not_hide_an_independent_query
    assert_equal [['CQRS/MultipleControllerModels', 3]], offenses(<<~RUBY)
      before_action do
        Post.joins(:user)
        User.find(1)
      end
    RUBY
  end

  def test_configuration
    config = <<~YAML
      CQRS/MultipleControllerModels:
        AdditionalMethods: [published]
        IgnoredModels: [Audit]
    YAML
    assert_equal [['CQRS/MultipleControllerModels', 4]], offenses(<<~RUBY, config: config)
      def index
        Post.published
        Audit.all
        Comment.all
      end
    RUBY
  end

  def test_commands_are_out_of_scope
    assert_empty offenses(<<~RUBY, file: 'commands/create_post_command.rb')
      def call
        Post.transaction { User.find(1); Post.create! }
      end
    RUBY
  end

  def test_queries_are_out_of_scope
    assert_empty offenses(<<~RUBY, file: 'queries/post_index_query.rb')
      def call
        ApplicationRecord.transaction { [Post.all, User.all] }
      end
    RUBY
  end
end
