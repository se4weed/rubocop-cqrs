# rubocop-rails-cqrs

[日本語](README.ja.md)

These RuboCop cops help you move complex logic out of Rails controllers and
into dedicated classes following Command Query Responsibility Segregation (CQRS).

- **Command classes** in `app/commands/` coordinate changes to application state,
  such as creating an order and reserving stock in one transaction.
- **Query classes** in `app/queries/` handle complex reads, such as combining
  order and customer data for a dashboard.

Controllers can still handle simple lookups and writes directly. The cops flag
two patterns that suggest a controller is taking on too much responsibility.

| Cop | What it flags | Where to move the logic |
| --- | --- | --- |
| `CQRS/ControllerTransaction` | Calls to `transaction` | A command in `app/commands/` |
| `CQRS/MultipleControllerModels` | Direct access to more than one model in a method | A model method, a command, or a query |

Both cops check Ruby files under `app/controllers/`, including concerns and
private methods. Neither cop supports autocorrection.

## Installation

Requires Ruby 2.7 or later and RuboCop 1.72 or later in the 1.x series.
[RubyGems.org](https://rubygems.org/gems/rubocop-rails-cqrs)

### Bundler

Add the gem to your application's `Gemfile`.

```ruby
gem 'rubocop-rails-cqrs', group: :development, require: false
```

Install the gem.

```sh
bundle install
```

Enable the plugin in `.rubocop.yml`.

```yaml
plugins:
  - rubocop-rails-cqrs
```

If you previously copied the cops into your application, remove
`.rubocop-cqrs.yml` from `inherit_from` when switching to the plugin.

Run both cops from the application root.

```sh
bundle exec rubocop --only CQRS app/controllers
```

### RubyGems CLI

```sh
gem install rubocop-rails-cqrs
```

Add the same `plugins` entry to `.rubocop.yml` and run RuboCop from the
application root.

```sh
rubocop --only CQRS app/controllers
```

## Example Rails layout

- `app/controllers/orders_controller.rb` handles HTTP requests and responses.
- `app/commands/create_order_command.rb` defines `CreateOrderCommand`, which manages writes and transactions.
- `app/queries/order_index_query.rb` defines `OrderIndexQuery`, which reads from multiple models.

The class names and `.call` convention are examples. The cops enforce neither.

## CQRS/ControllerTransaction

This cop flags every call to `transaction`, including calls without an explicit
receiver. Let the command decide which writes belong in the transaction.

> Move this transaction out of the controller and into a command in app/commands/.

```ruby
# Flagged
def create
  ApplicationRecord.transaction { Order.create!(order_params) }
end

# Allowed
def create
  order = CreateOrderCommand.call(order_params)
  render json: order, status: :created
end
```

## CQRS/MultipleControllerModels

This cop counts distinct model constants used in recognized Active Record calls.
It reports an error on the first use of each additional model within a method.
Reads and writes both count, including direct writes such as `Item.create!` and
`Item.new(item_params).save!`. Repeated calls on the same model are allowed.

Blocks inside a method share its count. Outside methods, each outermost block
(such as a `before_action` block) has its own count.

> The controller accesses Order and Customer directly. Move this logic into a
> model method, a command, or a query.

```ruby
# Flagged at Customer
def index
  @orders = Order.where(active: true)
  @customers = Customer.all
end

# Allowed
def index
  @orders, @customers = OrderIndexQuery.call
end

# Allowed because only Order counts
def show
  @order = Order.preload(:items).eager_load(:customer).joins(:shop).find(params[:id])
end
```

### Joins and eager loading

The cop ignores expressions inside the arguments to `preload`, `eager_load`,
`includes`, `joins`, `left_joins`, and `left_outer_joins`. The example above
still counts `Order`, so a separate `Customer.find` in `show` would be flagged.

In `Order.joins(:customer).merge(Customer.active)`, the call to `Customer.active`
is outside the arguments to `joins`. It counts as a second model if you add
`active` to `AdditionalMethods`.

### Configuration

Use `AdditionalMethods` to recognize custom scopes and `IgnoredModels` to skip
constants that share method names with Active Record. Add these settings to
your application's `.rubocop.yml`.

```yaml
CQRS/MultipleControllerModels:
  AdditionalMethods: [published, active]
  IgnoredModels: ['ExternalApi::Client']
```

### Limitations

The cop uses constant names as a proxy for database tables. It does not inspect
SQL or Rails model definitions. Two models that share a table through
single-table inheritance (STI) count separately.

The cop cannot track associations such as `current_user.orders`, calls through
variables, raw SQL, or unregistered custom scopes. It also cannot combine model
access across separate methods or callbacks.

## Tests

Run the test suite from the repository root.

```sh
bundle install
bundle exec ruby -e 'Dir["test/*_test.rb"].sort.each { |file| require_relative file }'
```

Run a single cop's tests with `bundle exec ruby test/controller_transaction_test.rb`
or `bundle exec ruby test/multiple_controller_models_test.rb`.

## Building the gem

```sh
gem build rubocop-rails-cqrs.gemspec
```

To try a local checkout in an application, add `path: '../rubocop-rails-cqrs'` to
the Gemfile entry and run `bundle install`.

## License

Released under the [MIT License](LICENSE).
