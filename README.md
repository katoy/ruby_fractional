# ruby_fractional

[![CI](https://github.com/katoy/ruby_fractional/actions/workflows/ci.yml/badge.svg)](https://github.com/katoy/ruby_fractional/actions/workflows/ci.yml)

分数 (有理数) と循環小数の表記を相互に変換する Ruby のクラス `Fractional` です。
循環する部分を `{}` で囲んで表します。

```ruby
Fractional.new(1, 7).to_s             # => "0.{142857}"
Fractional.parse("0.1{6}").rational   # => (1/6)
```

## 目次

- [概要](#概要)
- [動作環境](#動作環境)
- [セットアップ](#セットアップ)
- [使い方](#使い方)
  - [生成する](#生成する)
  - [文字列から読み込む](#文字列から読み込む)
  - [小数展開の中身を見る](#小数展開の中身を見る)
  - [エラー](#エラー)
- [循環小数の表記](#循環小数の表記)
- [API](#api)
- [仕組み](#仕組み)
- [テスト](#テスト)
  - [Lint](#lint)
  - [カバレッジ](#カバレッジ)
  - [CI](#ci)
- [ディレクトリ構成](#ディレクトリ構成)
- [TODO](#todo)
- [関連プロジェクト](#関連プロジェクト)

## 概要

- 整数の組 (分子, 分母)、`Rational`、循環小数の文字列のどれからでも生成できます。
- `to_s` で循環小数の表記に、`rational` で `Rational` に変換できます。
- 負の数、0、何百桁もある大きな数も扱えます。
- 循環節が長くても速く求まります (例: 1/99991 の約 5 万桁を数ミリ秒)。

## 動作環境

| 項目 | バージョン | 備考 |
| --- | --- | --- |
| Ruby | 4.0.10 | `.tool-versions` で asdf に指定。コードはパターンマッチを使うので 3.0 以上が必要 |
| Bundler | 4.0.20 | Ruby 4.0.10 に同梱 |
| RSpec | 4.0.0.beta1 | テスト用。diff-lcs 2.x を使うためベータ版を採用 |
| Rake | 13.4 | lint とテストの実行用 |
| RuboCop | 1.93 | lint 用。rubocop-rspec 3.11、rubocop-rake 0.7 も使う |
| SimpleCov | 1.3 | カバレッジ計測用 |

## セットアップ

[asdf](https://asdf-vm.com/) で Ruby を入れ、依存 gem をインストールします。

```sh
git clone https://github.com/katoy/ruby_fractional.git
cd ruby_fractional

asdf plugin add ruby   # ruby プラグインが未導入の場合のみ
asdf install           # .tool-versions の Ruby 4.0.10 を入れる
bundle install
```

gem としては公開していないので、`lib` を読み込みパスに加えて使います。

```sh
irb -I lib -r fractional
```

```ruby
# スクリプトから使う場合
require_relative "lib/fractional"
```

## 使い方

### 生成する

`Fractional.new` には次のいずれかを渡します。

```ruby
Fractional.new(1, 7).to_s             # => "0.{142857}"  分子と分母
Fractional.new(1, 6).to_s             # => "0.1{6}"
Fractional.new(-4, 3).to_s            # => "-1.{3}"      負の数
Fractional.new(3).to_s                # => "3"           分母を省略すると 1
Fractional.new(Rational(5, 2)).to_s   # => "2.5"         Rational
Fractional.new("0.{3}").rational      # => (1/3)         循環小数の文字列
```

### 文字列から読み込む

`Fractional.parse` は文字列だけを受け付けます。

```ruby
Fractional.parse("0.1{6}").rational   # => (1/6)
Fractional.parse("-1.{3}").rational   # => (-4/3)
Fractional.parse("0.{9}").to_s        # => "1"
Fractional.parse(".5").to_s           # => "0.5"
Fractional.parse("+2.50").to_s        # => "2.5"
```

読み込んだ値を `to_s` で出力すると、[正規化された表記](#循環小数の表記) になります。

### 小数展開の中身を見る

```ruby
f = Fractional.new(-25, 12)
f.to_s        # => "-2.08{3}"
f.sign        # => -1
f.fix_num     # => [2, 0, 8]   循環しない部分 (先頭は整数部)
f.repeat_num  # => [3]         循環する部分
f.rational    # => (-25/12)
```

### エラー

| 状況 | 例外 | メッセージ |
| --- | --- | --- |
| `new` に受け付けない型や組み合わせを渡した | `ArgumentError` | `bad initialize value.` |
| 循環小数として読めない文字列、または文字列以外を `parse` に渡した | `ArgumentError` | `Bad String` |
| 分母が 0 | `ZeroDivisionError` | `divided by 0` |

```ruby
Fractional.new(1.5)          # ArgumentError: bad initialize value.  (Float は不可)
Fractional.new(1, 2.0)       # ArgumentError: bad initialize value.
Fractional.parse("1.2.3")    # ArgumentError: Bad String
Fractional.parse(12)         # ArgumentError: Bad String
Fractional.new(1, 0)         # ZeroDivisionError: divided by 0
```

## 循環小数の表記

書式は次のとおりです。`[]` は省略できる部分です。

```text
[符号] 整数部 [ . 小数部 [ {循環部} ] ]
```

| 表記 | 値 | 説明 |
| --- | --- | --- |
| `12` | 12 | 整数 |
| `-0.5` | -1/2 | 有限小数 |
| `0.{3}` | 1/3 | 小数第 1 位から 3 が循環 |
| `0.1{6}` | 1/6 | 1 のあとに 6 が循環 |
| `0.{142857}` | 1/7 | 6 桁の循環 |
| `-2.08{3}` | -25/12 | 負の循環小数 |

**読み込み (`parse`) で受け付ける書き方**

- 先頭の `+` (`"+0.5"`)
- 整数部の省略 (`".5"`)
- 末尾の 0 (`"2.50"`)
- `9` の循環 (`"0.{9}"` は 1)

**読み込めない文字列の例**

`""`、`"-"`、`"."`、`"1{3}"` (小数点のない循環部)、`"1.2.3"`、`" 1"` (空白入り)、`"abc"`

**出力 (`to_s`) の表記**

出力は常に次の形にそろえます (正規化)。

- 整数部は必ず書く (`"0.5"`)
- 符号は負のときの `-` だけ
- 末尾に 0 を付けない
- 9 の循環は出さない
- 0 は `"0"`

## API

| メソッド | 戻り値 | 説明 |
| --- | --- | --- |
| `Fractional.new(a = 0, b = nil)` | `Fractional` | `a` は `Integer` (`b` は分母の `Integer` か省略)、`Rational`、`String` (`b` は省略) |
| `Fractional.parse(str)` | `Fractional` | 循環小数の文字列から生成する |
| `#to_s` | `String` | 循環小数の表記 |
| `#rational` | `Rational` | 値そのもの |
| `#sign` | `Integer` | 負なら `-1`、0 以上なら `1` |
| `#fix_num` | `Array<Integer>` | 循環しない部分の数字。先頭は整数部、続きは小数部の各桁 |
| `#repeat_num` | `Array<Integer>` | 循環する部分の各桁。有限小数なら `[]` |

## 仕組み

**分数 → 循環小数 (`to_s`)**

筆算と同じように「余りを 10 倍して分母で割る」を繰り返します。
余りとその余りから求めた桁の位置をハッシュに記録しておき、同じ余りが再び現れたら、その位置から先が循環節です。
余りが 0 になれば有限小数です。

```text
1/6:  1 ÷ 6 = 0 余り 1  → 整数部 0
     10 ÷ 6 = 1 余り 4  → 小数第 1 位 1
     40 ÷ 6 = 6 余り 4  → 小数第 2 位 6 (余り 4 が再出現 → 6 から循環)
     => "0.1{6}"
```

**循環小数 → 分数 (`parse`)**

整数部を I、小数部を F (k 桁)、循環部を R (n 桁) とすると、次の式で求めます。

```text
値 = (I と F を並べた整数) / 10^k  +  R / ((10^n - 1) × 10^k)
```

例: `0.1{6}` は `1/10 + 6/(9 × 10) = 1/6`

## テスト

```sh
bundle exec rake    # lint → テスト → カバレッジ検査をまとめて実行
```

`rake` のデフォルトタスクは `rubocop` と `spec` です。どれか 1 つでも失敗すると、終了コードが 0 以外になります。

- 1/1 〜 1/120 と、そのそれぞれの負の値について、分数と循環小数の表記を相互に変換できることを確かめています。
- 不正な入力でエラーになることも確かめています。
- `.rspec` で `--warnings` を指定しているので、Ruby の警告も表示されます。
- テストに `focus: true` を付けると、そのテストだけを実行します。

### Lint

[RuboCop](https://rubocop.org/) に、RSpec 用と Rake 用の拡張を加えて検査します。設定は `.rubocop.yml` にあります。

```sh
bundle exec rubocop                     # 検査だけ
bundle exec rake rubocop:autocorrect    # 安全に直せる指摘を自動修正
```

### カバレッジ

[SimpleCov](https://github.com/simplecov-ruby/simplecov) で `lib` のカバレッジを計測します。
**行カバレッジと分岐カバレッジのどちらかが 100% を下回ると、テストが通っても失敗にします** (設定は `spec/spec_helper.rb`)。

- レポートは `coverage/index.html` に出力されます。
- ファイルや example を絞って `rspec` を実行すると、カバレッジが 100% に届かないため失敗と表示されます。テスト自体の成否は `examples, N failures` の行で確かめてください。

### CI

GitHub Actions ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) で、`master` への push と pull request のたびに `bundle exec rake` を実行します。
つまり lint、テスト、カバレッジ 100% のすべてを検査します。
Ruby は `.tool-versions` と同じバージョンを使います。

## ディレクトリ構成

```text
.
├── .github/
│   └── workflows/
│       └── ci.yml              # GitHub Actions の CI 設定
├── lib/
│   └── fractional.rb           # 本体
├── spec/
│   ├── spec_helper.rb          # RSpec の設定
│   └── lib/
│       └── fractional_spec.rb  # テスト
├── .gitignore                  # Git で管理しないファイルの指定
├── .rspec                      # rspec コマンドの既定オプション
├── .rubocop.yml                # RuboCop の設定
├── .tool-versions              # asdf の Ruby バージョン指定
├── Gemfile / Gemfile.lock
├── README.md
└── Rakefile                    # rake のデフォルトタスク = spec
```

## TODO

- 演算子をサポートする (`+`、`-`、`*`、`/`、`%`、`==`、`!=`、`<`、`<=`、`>`、`>=`)
- RSpec 4 の正式版が出たら `bundle update rspec` で上げる

## 関連プロジェクト

- [katoy/scala_rational](https://github.com/katoy/scala_rational): 分数と循環小数を扱える Scala ライブラリ
