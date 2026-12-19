# CQRS を使う Rails アプリ向けの Controller 検査

## Rails アプリの配置例

- `app/controllers/orders_controller.rb` でリクエストを受け、Command や Query を呼び出します。
- `app/commands/create_order_command.rb` の `CreateOrderCommand` が更新とトランザクションを管理します。
- `app/queries/order_index_query.rb` の `OrderIndexQuery` が複数モデルを使った検索を担当します。

この2つの Cop は `app/controllers/` 配下だけを検査します。
Command と Query のクラス名や呼び出し方法は例で、命名規則は強制しません。

## 導入

RuboCop を導入済みの Rails アプリで、同梱の `.rubocop-cqrs.yml` を
Rails ルートに、`lib/rubocop/cop/cqrs/` の2ファイルを同じ相対パスに配置します。
既存の `.rubocop.yml` の `inherit_from` に次の項目を追加します。

```yaml
inherit_from:
  - .rubocop-cqrs.yml
```

```sh
bundle exec rubocop --only CQRS app/controllers
```

設定ファイルの位置を基準に Include が解決されるため、設定を別のディレクトリに移す場合は
Include と require を調整してください。対象は app/controllers 以下の Ruby ファイルで、
concerns と private メソッドを含みます。自動修正は行いません。

## CQRS/ControllerTransaction

レシーバーの有無や種類を問わず transaction 呼び出しを検出します。
複数の更新をまとめる責務は Command に移します。

```ruby
# 違反
def create
  ApplicationRecord.transaction { Order.create!(order_params) }
end

# 許可
def create
  order = CreateOrderCommand.call(order_params)
  render json: order, status: :created
end
```

## CQRS/MultipleControllerModels

メソッドごとに、Active Record の代表的なメソッドを直接呼ぶ定数名を数えます。
2種類目以降の各モデルの初出を指摘します。メソッド内のブロックも合算します。
メソッド外の before_action などは外側のブロック単位で集計します。

```ruby
# 違反
def index
  @orders = Order.where(active: true)
  @customers = Customer.all
end

# 許可
def index
  @orders, @customers = OrderIndexQuery.call
end

# 許可
def show
  @order = Order.preload(:items).eager_load(:customer).joins(:shop).find(params[:id])
end
```

preload、eager_load、includes、joins、left_joins、left_outer_joins の
引数内は数えません。起点の Order は1種類と数え、別途 Customer.find を呼ぶと違反です。
joins の後の merge(Customer.active) は結合の引数外なので、active を検査対象に
追加した場合は Customer も数えます。

独自スコープや、同名のメソッドを持つモデル以外の定数は、アプリの .rubocop.yml で調整できます。

```yaml
CQRS/MultipleControllerModels:
  AdditionalMethods: [published, active]
  IgnoredModels: ['ExternalApi::Client']
```

SQL や Rails のモデル定義は解析しません。STI など同じテーブルの別モデルも別々に数えます。
関連経由の current_user.orders、変数経由の呼び出し、生 SQL、未登録の独自スコープ、
別メソッドやコールバックをまたぐ参照は追跡しません。単一モデルへの直接更新は許可します。

## テスト

Ruby 3.3.8、RuboCop 1.39.0、Minitest で確認しています。
このディレクトリで `ruby test/controller_cops_test.rb` を実行します。
