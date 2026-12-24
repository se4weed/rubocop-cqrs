# frozen_string_literal: true

require 'set'

module RuboCop
  module Cop
    module CQRS
      # Count independent Active Record model accesses within each controller method.
      class MultipleControllerModels < Base
        MSG = 'The controller accesses %<first>s and %<other>s directly. ' \
              'Move this logic into a model method, a command, or a query.'
        ASSOCIATIONS = %i[preload eager_load includes joins left_joins left_outer_joins].freeze
        CONSTRUCTOR_WRITES = %i[create create! save save! update update!].freeze
        METHODS = (ASSOCIATIONS + %i[
          all where rewhere invert_where unscoped select reselect distinct order reorder
          group regroup having limit offset from lock readonly with extending none
          references merge or and unscope only except reverse_order optimizer_hints
          find find_by find_by! find_sole_by sole find_by_sql count_by_sql
          first first! last last! take take! second third exists? any? many?
          find_each find_in_batches in_batches pluck pick ids count sum average
          minimum maximum calculate load_async
          create create! create_with find_or_create_by find_or_create_by!
          create_or_find_by create_or_find_by! find_or_initialize_by
          update update! update_all delete delete_all delete_by destroy destroy!
          destroy_all destroy_by insert insert! insert_all insert_all! upsert upsert_all
          touch_all increment_counter decrement_counter update_counters
        ]).to_set.freeze

        def on_new_investigation
          @models = {}.compare_by_identity
          @methods = METHODS | cop_config.fetch('AdditionalMethods', []).map(&:to_sym)
          @ignored = cop_config.fetch('IgnoredModels', [])
        end

        def on_send(node)
          model = model_receiver(node)
          name = model&.const_name&.delete_prefix('::')
          return if !name || @ignored.include?(name)

          scope = enclosing_scope(node)
          return unless scope

          models = (@models[scope] ||= Set.new)
          return unless models.add?(name) && models.size > 1

          add_offense(model, message: format(MSG, first: models.first, other: name))
        end
        alias on_csend on_send

        private

        def model_receiver(node)
          receiver = node.receiver
          return receiver if receiver&.const_type? && query_method?(node.method_name)
          return unless CONSTRUCTOR_WRITES.include?(node.method_name)
          return unless receiver&.send_type? || receiver&.csend_type?

          receiver.receiver if receiver.method_name == :new && receiver.receiver&.const_type?
        end

        def query_method?(name)
          @methods.include?(name) || name.to_s.start_with?('find_by_')
        end

        # Follow the receiver of a join, but ignore its argument subtrees.
        def enclosing_scope(node)
          child = node
          callback = nil
          node.each_ancestor do |parent|
            return parent if %i[def defs].include?(parent.type)
            break if %i[class module].include?(parent.type)
            return nil if association_argument?(parent, child)

            callback = parent if %i[block numblock itblock].include?(parent.type)
            child = parent
          end
          callback
        end

        def association_argument?(parent, child)
          (parent.send_type? || parent.csend_type?) &&
            ASSOCIATIONS.include?(parent.method_name) && !parent.receiver.equal?(child)
        end
      end
    end
  end
end
