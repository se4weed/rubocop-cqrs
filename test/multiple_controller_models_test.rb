# frozen_string_literal: true

require_relative 'test_helper'

class MultipleControllerModelsTest < RuboCopTest
  COP_NAME = 'CQRS/MultipleControllerModels'

  def test_independent_roots
    assert_equal [4, 6], offense_lines(<<~RUBY)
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
    actual = offenses(<<~RUBY)
      def create
        Order.create!(order_params)
        Item.create!(item_params)
        Shipment.new(shipment_params).save!
      end
    RUBY
    assert_equal [3, 4], actual.map { |offense| offense.dig('location', 'line') }
    assert_equal %w[error error], actual.map { |offense| offense.fetch('severity') }
  end

  def test_counts_a_constructor_followed_by_a_write
    assert_equal [5], offense_lines(<<~RUBY)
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
    assert_equal [3], offense_lines(<<~RUBY)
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
    assert_equal [4], offense_lines(<<~RUBY, config: config)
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
        User.find(1)
        Post.create!
      end
    RUBY
  end

  def test_queries_are_out_of_scope
    assert_empty offenses(<<~RUBY, file: 'queries/post_index_query.rb')
      def call
        [Post.all, User.all]
      end
    RUBY
  end
end
