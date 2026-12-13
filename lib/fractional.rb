# frozen_string_literal: true

# 有理数を循環小数の表記と相互に変換する。
#   循環する部分は {} で囲んで表す。例: 1/6 <=> "0.1{6}"
class Fractional
  # 循環小数の表記: [符号] 整数部 [. 小数部 [{循環部}]]
  #   例: "12", "-0.5", "+0.1{6}", ".5"
  FORMAT = /\A(?<sign>[+-]?)(?<int>\d*)(?:\.(?<fix>\d*)(?:\{(?<rep>\d*)\})?)?\z/
  private_constant :FORMAT

  attr_reader :sign, :fix_num, :repeat_num, :rational

  # value には Integer (denominator は分母の Integer か nil)、Rational、String のいずれかを渡す。
  def initialize(value = 0, denominator = nil)
    @rational = to_rational(value, denominator)
    @sign, @fix_num, @repeat_num = expand(@rational)
  end

  def self.parse(str)
    raise ArgumentError, 'Bad String' unless str.is_a?(String)

    new(str)
  end

  def to_s
    int, *fraction = @fix_num
    str = "#{'-' if @sign.negative?}#{int}"
    str += ".#{fraction.join}" unless fraction.empty? && @repeat_num.empty?
    str += "{#{@repeat_num.join}}" unless @repeat_num.empty?
    str
  end

  private

  def to_rational(value, denominator)
    case [value, denominator]
    in [Integer, Integer | nil] then Rational(value, denominator || 1)
    in [Rational, nil]          then value
    in [String, nil]            then parse_rational(value)
    else raise ArgumentError, 'bad initialize value.'
    end
  end

  # 循環小数の表記を Rational に変換する。
  def parse_rational(str)
    m = FORMAT.match(str)
    raise ArgumentError, 'Bad String' if m.nil? || !str.match?(/\d/)

    value = digits_to_rational(m[:int], m[:fix].to_s, m[:rep].to_s)
    m[:sign] == '-' ? -value : value
  end

  # 整数部 int、小数部 fix、循環部 rep の数字列が表す値を返す。
  #   値 = (int と fix を並べた整数) / 10^k + rep / ((10^n - 1) * 10^k)
  #   (k は fix の桁数、n は rep の桁数)
  def digits_to_rational(int, fix, rep)
    scale = 10**fix.size
    value = Rational("#{int}#{fix}".to_i, scale)
    rep.empty? ? value : value + Rational(rep.to_i, ((10**rep.size) - 1) * scale)
  end

  # 有理数 rational の小数展開を [符号, 循環しない部分, 循環する部分] で返す。
  #   循環しない部分の先頭要素は整数部。
  #   配列は外から書き換えられないよう freeze する。
  #   例: 1/3 => [1, [0], [3]]
  #       1/7 => [1, [0], [1, 4, 2, 8, 5, 7]]
  def expand(rational)
    sign = rational.negative? ? -1 : 1
    digits, start = long_division(rational.numerator.abs, rational.denominator)
    [sign, digits[0...start].freeze, digits[start..].freeze]
  end

  # 筆算で numerator / denominator を割り、[整数部と小数の各桁, 循環が始まる位置] を返す。
  #   割り切れるときは、循環が始まる位置として桁数 (末尾) を返す。
  def long_division(numerator, denominator)
    quotient, rem = numerator.divmod(denominator)
    digits = [quotient]
    seen = {} # 余り => その余りから求める桁の位置
    until rem.zero? || seen.key?(rem)
      seen[rem] = digits.size
      quotient, rem = (rem * 10).divmod(denominator)
      digits << quotient
    end
    [digits, seen.fetch(rem, digits.size)]
  end
end
