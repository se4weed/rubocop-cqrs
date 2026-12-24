# rubocop-rails-cqrs

[English](README.md)

rubocop-rails-cqrs は Rails のコントローラーから複雑な処理を切り出すためのカスタム Cop を2つ提供します。CQRS（Command Query Responsibility Segregation）に沿って、更新処理と読み取り処理を別々のクラスに分けます。

- Command クラスには複雑な更新処理をまとめます。たとえば、注文の作成と在庫の確保を1つのトランザクションで行います。
- Query クラスには複雑な読み取り処理をまとめます。たとえば、ダッシュボードに表示する注文情報と顧客情報を組み合わせます。

単純な検索や更新はコントローラーで直接行えます。処理を切り出す目安として、次の2つの Cop がコントローラーを検査します。

| Cop | 指摘する箇所 | 処理の移動先 |
| --- | --- | --- |
| `CQRS/ControllerTransaction` | `transaction` の呼び出し | `app/commands/` の Command クラス |
| `CQRS/MultipleControllerModels` | 1つのメソッドで2種類以上のモデルを直接操作する箇所 | Model のメソッド、Command クラス、または Query クラス |

## Rails アプリの配置例

- `app/controllers/orders_controller.rb` でリクエストを受け取り、Command や Query を呼び出してレスポンスを返します。
- `app/commands/create_order_command.rb` の `CreateOrderCommand` が更新とトランザクションを管理します。
- `app/queries/order_index_query.rb` の `OrderIndexQuery` が複数のモデルからデータを取得します。

Command と Query のクラス名や `.call` での呼び出し方は一例です。どちらの Cop も命名規則や呼び出し方を指定しません。

## 導入

Ruby 2.7 以降と、RuboCop 1.72 以降の 1.x 系が必要です。
[RubyGems.org](https://rubygems.org/gems/rubocop-rails-cqrs)

### Bundler

Rails アプリの `Gemfile` に追加します。

```ruby
gem 'rubocop-rails-cqrs', group: :development, require: false
```

gem をインストールします。

```sh
bundle install
```

`.rubocop.yml` にプラグインを追加します。

```yaml
plugins:
  - rubocop-rails-cqrs
```

以前 Cop をコピーして使っていた場合は、プラグインへの切り替え時に `inherit_from` から `.rubocop-cqrs.yml` を外してください。

Rails アプリのルートで次のコマンドを実行します。

```sh
bundle exec rubocop --only CQRS app/controllers
```

### RubyGems CLI

```sh
gem install rubocop-rails-cqrs
```

`.rubocop.yml` に同じ `plugins` の設定を追加し、アプリのルートで実行します。

```sh
rubocop --only CQRS app/controllers
```

どちらの Cop も `app/controllers/` 配下の Ruby ファイルだけを検査します。コントローラーの concern や private メソッドも対象です。自動修正は行いません。

## CQRS/ControllerTransaction

レシーバーの有無や種類を問わず、すべての `transaction` 呼び出しを指摘します。どの更新を1つのトランザクションにまとめるかは Command クラスで決めます。

> Move this transaction out of the controller and into a command in app/commands/.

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

メソッドごとに、Active Record の代表的な呼び出しに現れるモデル定数の種類を数えます。読み取りに加えて、`Item.create!` や `Item.new(item_params).save!` のような書き込みも対象です。同じモデルは何度使っても1種類です。2種類目以降は、各モデルが最初に現れた箇所をエラーとして指摘します。

メソッド内のブロックで使ったモデルもそのメソッドの集計に含めます。メソッドの外にある `before_action` などのブロックでは最も外側のブロックごとにモデルの種類を数えます。

> The controller accesses Order and Customer directly. Move this logic into a
> model method, a command, or a query.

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

### 結合と関連の一括読み込み

`preload`、`eager_load`、`includes`、`joins`、`left_joins`、`left_outer_joins` の引数に含まれるモデルは数えません。上の `show` で数えるのは `Order` だけです。同じメソッドで別に `Customer.find` を呼ぶと、2種類目のモデルとして `Customer` を指摘します。

`Order.joins(:customer).merge(Customer.active)` では、`Customer.active` は `joins` の引数の外にあります。`active` を `AdditionalMethods` に追加すると `Customer` も数えます。

### 独自のスコープと検査対象外の定数

アプリの `.rubocop.yml` で、検査したい独自のスコープを `AdditionalMethods` に追加できます。モデル以外のクラスに Active Record と同名のメソッドがある場合は、クラス名を `IgnoredModels` に指定すると検査対象から外せます。

```yaml
CQRS/MultipleControllerModels:
  AdditionalMethods: [published, active]
  IgnoredModels: ['ExternalApi::Client']
```

### 検査の限界

この Cop は定数名でモデルを区別します。SQL や Rails のモデル定義は解析しないため、単一テーブル継承（STI）で同じテーブルを使うモデルも別々に数えます。

`current_user.orders` のように関連をたどる処理、変数を介した呼び出し、生 SQL、未登録の独自スコープは追跡できません。複数のメソッドやコールバックにまたがる参照もまとめて数えません。

## テストの実行

このリポジトリのルートで次のコマンドを実行してください。

```sh
bundle install
bundle exec ruby -e 'Dir["test/*_test.rb"].sort.each { |file| require_relative file }'
```

Cop ごとに実行する場合は、`bundle exec ruby test/controller_transaction_test.rb` または `bundle exec ruby test/multiple_controller_models_test.rb` を使います。

## gem のビルド

```sh
gem build rubocop-rails-cqrs.gemspec
```

ローカルのチェックアウトをアプリで試す場合は、`Gemfile` の gem 指定に `path: '../rubocop-rails-cqrs'` を追加して `bundle install` を実行してください。

## ライセンス

[MIT ライセンス](LICENSE)で配布します。
