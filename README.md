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
- [高速化の工夫](#高速化の工夫)
- [リーマン予想と分数の循環小数の関係](#リーマン予想と分数の循環小数の関係)
  - [1/p の循環節の長さ](#1p-の循環節の長さ)
  - [完全循環素数とアルティン予想](#完全循環素数とアルティン予想)
  - [一般化リーマン予想との関係](#一般化リーマン予想との関係)
  - [実際に数えてみる](#実際に数えてみる)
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
- 循環節が長くても速く求まります (例: 1/99991 の約 5 万桁を約 1 ミリ秒、1/10000019 の約 1000 万桁を約 0.6 秒)。工夫は [高速化の工夫](#高速化の工夫) を参照してください。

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
| 循環節が長すぎて扱えない (例: 約 1 兆桁) | `ArgumentError` | `exponent is too large` (Ruby が出すもの) |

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

`fix_num` と `repeat_num` が返す配列は freeze してあり、書き換えようとすると `FrozenError` になります。

## 仕組み

**分数 → 循環小数 (`new`)**

既約分数 n/d の小数部の形は、分母 d を 2 と 5 とそれ以外に分けると決まります。

```text
d = 2^a × 5^b × r   (r は 2 でも 5 でも割り切れない)

循環しない部分の桁数 = max(a, b)
循環節の長さ L      = 10^L ≡ 1 (mod r) となる最小の L   (r = 1 なら有限小数)
```

桁の数字は、筆算を 1 桁ずつ進めずに、割り算 1 回ずつでまとめて求めます。
循環しない部分を取り除いた残り (余り / d) は、長さ L の純循環小数 0.{R} です。
0.{R} = R / (10^L − 1) なので、循環節 R = 余り × (10^L − 1) ÷ d となります。

```text
1/12: 12 = 2^2 × 3 なので、循環しない部分は 2 桁、循環節は 1 桁 (10^1 ≡ 1 (mod 3))
      循環しない部分  1 × 10^2 ÷ 12 = 8 余り 4   → "08"
      循環節          4 × (10^1 − 1) ÷ 12 = 3    → "3"
      => "0.08{3}"
```

**循環小数 → 分数 (`parse`)**

整数部を I、小数部を F (k 桁)、循環部を R (n 桁) とすると、次の式で求めます。

```text
値 = (I と F を並べた整数) / 10^k  +  R / ((10^n - 1) × 10^k)
```

例: `0.1{6}` は `1/10 + 6/(9 × 10) = 1/6`

## 高速化の工夫

C 拡張は使わず、Ruby だけで次の工夫をしています。
以前は筆算を 1 桁ずつ進め、余りをハッシュに記録して循環を見つけていました。

1. **1 桁ずつ筆算しない**:
   循環しない部分の桁数と循環節の長さを、[仕組み](#仕組み) のとおり数学的に求めます。
   循環を見つけるためのハッシュが要らなくなり、メモリも大きく減りました。
2. **循環節の長さを Baby-step Giant-step 法で求める**:
   10^L ≡ 1 (mod r) となる最小の L を、L 回ではなくおよそ 2√L 回の掛け算で求めます。
   L の大きさは事前に分からないので、探す範囲を広げながら調べます。
   1/10000019 (L = 10000018) でも 1 万回ほどの掛け算で済みます。
3. **循環節の数字を多倍長整数の割り算 1 回で出す**:
   余り × (10^L − 1) ÷ d を計算し、`Integer#to_s` で 10 進の数字列にします。
   Ruby の多倍長整数の計算は C で実装されていて、GMP 付きでビルドされた Ruby ではさらに速くなります。
4. **数字の文字列と配列の変換で、要素ごとのブロック呼び出しをしない**:
   文字列 → 配列は、`tr` で '0'〜'9' を値 0〜9 のバイトに置き換えてから `bytes` で取り出します。
   配列 → 文字列 (`to_s`) は、`pack('C*')` と `tr` で作ります。
   以前は `join` で、要素ごとに文字列を作っていました。

**計測結果** (秒、3 回の中央値。左が以前、右が今)

| 分数 | 循環節の桁数 | `new` | `to_s` | `parse` |
| --- | ---: | ---: | ---: | ---: |
| 1/99991 | 49,995 | 0.003 → 0.001 | 0.003 → 0.001 未満 | 0.004 → 0.001 |
| 1/1000003 | 166,667 | 0.012 → 0.004 | 0.010 → 0.001 | 0.014 → 0.007 |
| 1/(2^20 × 3^13) | 177,147 | 0.012 → 0.004 | 0.012 → 0.001 | 0.016 → 0.007 |
| 1/10000019 | 10,000,018 | 1.615 → 0.587 | 0.575 → 0.084 | 1.846 → 0.888 |

- 1/10000019 の `new` の最大メモリ使用量は、約 1,014 MB から約 183 MB に減りました。
- 計測環境は Ruby 4.0.10 (GMP 6.3.0 付き、YJIT は無効)、Apple Silicon の Mac です。
- 1/10000019 の `new` にかかる 0.59 秒のうち、約 0.5 秒は `Integer#to_s` による 10 進への変換です。
- `parse` の時間には、文字列の解析に加えて、`new` と同じ小数展開が含まれます。

**制約**

- 数字の配列そのものが循環節の桁数だけ要素を持つので、時間とメモリは今も桁数に比例します。1/100000007 (約 1 億桁) では `new` に約 10 秒かかります。
- 循環節が長すぎて 10^L を計算できないとき (例: 1/(999999999989 × 4) は約 1 兆桁) は、Ruby が `ArgumentError` (`exponent is too large`) を出して止まります。以前の実装では、メモリを使い果たすまで止まりませんでした。

**正しさの確認**

テストに 1 桁ずつ筆算する素朴な実装を用意し、結果を突き合わせています。
対象は、分母が 200 以下のすべての分数 (約 8 万件) と、2 や 5 を多く含む分母、巨大な分母です。

## リーマン予想と分数の循環小数の関係

「1/p の循環節は何桁になるか」という素朴な問いは、**一般化リーマン予想 (GRH)** につながっています。

### 1/p の循環節の長さ

2 と 5 以外の素数 p では、1/p は小数第 1 位から循環します。
循環節の長さ L は、10^L ≡ 1 (mod p) となる最小の L です (10 の p を法とする位数)。
フェルマーの小定理から、L は必ず p − 1 の約数になります。

```ruby
Fractional.new(1, 7).repeat_num.size    # => 6   7 - 1 桁 (最長)
Fractional.new(1, 13).repeat_num.size   # => 6   12 の約数
Fractional.new(1, 17).repeat_num.size   # => 16  17 - 1 桁 (最長)
```

### 完全循環素数とアルティン予想

循環節が最長の p − 1 桁になる素数を **完全循環素数** (full reptend prime) と呼びます。
これは「10 が p の原始根である」ことと同じです。

> 7, 17, 19, 23, 29, 47, 59, 61, 97, 109, 113, 131, … ([OEIS A001913](https://oeis.org/A001913))

[テスト](#テスト) の 1/1 〜 1/120 の表では、120 以下の素数 28 個 (2 と 5 を除く) のうち、上の 11 個が完全循環素数です。

では、完全循環素数は無限にあるのでしょうか。あるとしたら、素数のうちどのくらいの割合なのでしょうか。
これに答えるのが **アルティン予想** (E. Artin, 1927) です。

- 平方数でも −1 でもない整数 a は、無限に多くの素数 p の原始根になる。
- 原始根になる素数の割合も予想されている。a = 10 の場合は **アルティン定数** に一致する。

```text
アルティン定数 C = ∏ (1 − 1 / (p(p − 1)))  ≈ 0.3739558   (積はすべての素数 p にわたる)
```

つまり「素数のおよそ 37.4% で、1/p の循環節が最長になる」と予想されています。

### 一般化リーマン予想との関係

C. Hooley は 1967 年に、**一般化リーマン予想 (GRH) が正しければアルティン予想が成り立つ** ことを証明しました。

- 10 が p の原始根に **ならない** のは、p − 1 を割り切るある素数 q について、10 が p を法とする q 乗剰余になるときです。
- そこで、すべての素数 q について「そうなる素数 p」の割合を求め、包除原理で組み合わせます。
- 個々の q についての割合は、チェボタレフの密度定理で分かります (10 の q 乗根を加えた体 Q(ζ_q, 10^(1/q)) で p が完全分解する割合)。
- しかし、q が大きくなっても誤差を一様に抑えるには、これらの体のデデキント・ゼータ関数について、リーマン予想の類似 (GRH) が必要になります。

ここで使うのは、リーマンのゼータ関数 ζ(s) についての元のリーマン予想ではありません。それを代数体に広げた GRH です。

GRH を仮定しないと、底が 10 の完全循環素数が無限にあることさえ、まだ証明されていません。

### 実際に数えてみる

このライブラリで、10000 未満の素数を数えてみます。

```ruby
require "prime"

primes = Prime.each(10_000).reject { |p| [2, 5].include?(p) }
full = primes.select { |p| Fractional.new(1, p).repeat_num.size == p - 1 }
full.first(11)                          # => [7, 17, 19, 23, 29, 47, 59, 61, 97, 109, 113]
full.size.fdiv(primes.size).round(4)    # => 0.3806
```

`prime` は Ruby に同梱の gem です。`irb -I lib -r fractional` のように直接実行すれば読み込めます。`bundle exec` で動かすときは Gemfile に追加してください。

範囲を広げると、割合はアルティン定数に近づいていきます。
p < 10⁴ まではこのライブラリで数えました。それより大きい範囲は桁数が多くなるため、`10.pow((p - 1) / q, p)` で位数を直接判定しています。

| 範囲 | 完全循環素数 / 素数 (2, 5 を除く) | 割合 |
| --- | ---: | ---: |
| p < 10³ | 60 / 166 | 36.14% |
| p < 10⁴ | 467 / 1,227 | 38.06% |
| p < 10⁵ | 3,617 / 9,590 | 37.72% |
| p < 10⁶ | 29,500 / 78,496 | 37.58% |
| p < 10⁷ | 248,881 / 664,577 | 37.45% |
| アルティン定数 | | 37.40% |

参考:

- [Artin's conjecture on primitive roots (Wikipedia)](https://en.wikipedia.org/wiki/Artin%27s_conjecture_on_primitive_roots)
- [Full reptend prime (Wikipedia)](https://en.wikipedia.org/wiki/Full_reptend_prime)
- C. Hooley, "On Artin's conjecture", *J. Reine Angew. Math.* 225 (1967), 209–220

## テスト

```sh
bundle exec rake    # lint → テスト → カバレッジ検査をまとめて実行
```

`rake` のデフォルトタスクは `rubocop` と `spec` です。どれか 1 つでも失敗すると、終了コードが 0 以外になります。

- 1/1 〜 1/120 と、そのそれぞれの負の値について、分数と循環小数の表記を相互に変換できることを確かめています。
- 高速化した小数展開が正しいことを、1 桁ずつ筆算する素朴な実装と約 8 万件の分数で突き合わせて確かめています。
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
