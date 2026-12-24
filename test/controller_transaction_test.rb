# frozen_string_literal: true

require_relative 'test_helper'

class ControllerTransactionTest < RuboCopTest
  COP_NAME = 'CQRS/ControllerTransaction'

  def test_transactions
    assert_equal [1, 2, 3, 4], offense_lines(<<~RUBY)
      ActiveRecord::Base.transaction do end
      transaction { save }
      application_record&.transaction { save }
      Post.transaction(requires_new: true) { save }
    RUBY
  end

  def test_commands_are_out_of_scope
    assert_empty offenses(<<~RUBY, file: 'commands/create_post_command.rb')
      def call
        Post.transaction { Post.create! }
      end
    RUBY
  end

  def test_queries_are_out_of_scope
    assert_empty offenses(<<~RUBY, file: 'queries/post_index_query.rb')
      def call
        ApplicationRecord.transaction { Post.all }
      end
    RUBY
  end
end
