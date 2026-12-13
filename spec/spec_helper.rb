# frozen_string_literal: true

# カバレッジを計測し、行・分岐のどちらかが 100% に満たなければ失敗にする。
# lib を読み込むより前に開始する必要がある。
require 'simplecov'
SimpleCov.start do
  add_filter '/spec/'
  coverage :line, minimum: 100
  coverage :branch, minimum: 100
end

require_relative '../lib/fractional'

RSpec.configure do |config|
  # 存在しないメソッドを部分ダブルでスタブできないようにする。
  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  # `:focus` を付けた example があればそれだけを実行し、なければ全件を実行する。
  config.filter_run_when_matching :focus

  # 前回の結果を保存し、--only-failures や --next-failure を使えるようにする。
  config.example_status_persistence_file_path = 'spec/examples.txt'

  # ファイルを 1 つだけ実行するときは、詳しい doc 形式で出力する。
  config.default_formatter = 'doc' if config.files_to_run.one?

  # 遅い example の上位 10 件を表示する。
  config.profile_examples = 10

  # 順序に依存したテストを見つけるため、ランダムな順で実行する。
  # 失敗を再現するときは、表示された seed を --seed で渡す。
  config.order = :random
  Kernel.srand config.seed
end
