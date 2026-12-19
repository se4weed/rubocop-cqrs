# frozen_string_literal: true

module RuboCop
  module Cop
    module CQRS
      # Keep the transaction boundary inside a command.
      class ControllerTransaction < Base
        MSG = 'Controller で transaction を開始せず、app/commands/ の Command に移してください。'
        RESTRICT_ON_SEND = %i[transaction].freeze

        def on_send(node)
          add_offense(node.loc.selector)
        end
        alias on_csend on_send
      end
    end
  end
end
