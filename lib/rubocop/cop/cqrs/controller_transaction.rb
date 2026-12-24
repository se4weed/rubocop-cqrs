# frozen_string_literal: true

module RuboCop
  module Cop
    module CQRS
      # Keep the transaction boundary inside a command.
      class ControllerTransaction < Base
        MSG = 'Move this transaction out of the controller and into a command in app/commands/.'
        RESTRICT_ON_SEND = %i[transaction].freeze

        def on_send(node)
          add_offense(node.loc.selector)
        end
        alias on_csend on_send
      end
    end
  end
end
