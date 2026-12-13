# frozen_string_literal: true

# 有理数を循環小数の表記と相互に変換する。
#   循環する部分は {} で囲んで表す。例: 1/6 <=> "0.1{6}"
class Fractional
  # 循環小数の表記: [符号] 整数部 [. 小数部 [{循環部}]]
  #   例: "12", "-0.5", "+0.1{6}", ".5"
  FORMAT = /\A(?<sign>[+-]?)(?<int>\d*)(?:\.(?<fix>\d*)(?:\{(?<rep>\d*)\})?)?\z/

  # 数字の文字 '0'〜'9' と、値 0〜9 のバイトを String#tr で相互に変換するための範囲
  DIGIT_CHARS = '0-9'
  DIGIT_BYTES = "\x00-\x09"
  private_constant :FORMAT, :DIGIT_CHARS, :DIGIT_BYTES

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
    str += ".#{digits_to_s(fraction)}" unless fraction.empty? && @repeat_num.empty?
    str += "{#{digits_to_s(@repeat_num)}}" unless @repeat_num.empty?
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
    int, rem = rational.numerator.abs.divmod(rational.denominator)
    fix, rep = fraction_digits(rem, rational.denominator)
    [sign, [int, *fix].freeze, rep.freeze]
  end

  # 既約分数 rem / den (0 <= rem < den) の小数部を [循環しない桁, 循環する桁] で返す。
  #   den = 2^a * 5^b * rest (rest は 10 と互いに素) とすると、
  #   循環しない桁数は max(a, b)、循環節の長さは 10^L ≡ 1 (mod rest) となる最小の L。
  #   どちらも 1 桁ずつ筆算せず、多倍長整数の割り算でまとめて求める。
  def fraction_digits(rem, den)
    pre, rest = split_twos_and_fives(den)
    head, rem = (rem * (10**pre)).divmod(den)
    fix = int_to_digits(head, pre)
    return [fix, []] if rem.zero?

    # 残りの rem / den は長さ len の純循環小数で、循環節 = rem * (10^len - 1) / den
    len = period_length(rest)
    [fix, int_to_digits(rem * ((10**len) - 1) / den, len)]
  end

  # den = 2^a * 5^b * rest と分解し、[max(a, b), rest] を返す。
  def split_twos_and_fives(den)
    twos = (den & -den).bit_length - 1 # 2 進数の末尾に並ぶ 0 の数
    rest = den >> twos
    fives = 0
    while (rest % 5).zero?
      rest /= 5
      fives += 1
    end
    [[twos, fives].max, rest]
  end

  # 10^L ≡ 1 (mod modulus) となる最小の L (10 の位数) を返す。modulus は 10 と互いに素な 2 以上の整数。
  #   L の大きさは事前に分からないので、探す範囲を広げながら period_length_within を呼ぶ。
  def period_length(modulus)
    step = 16
    step *= 4 until (len = period_length_within(modulus, step))
    len
  end

  # L <= step * (step + 1) の範囲で 10 の位数 L を Baby-step Giant-step 法で探す。見つからなければ nil。
  #   L の平方根に比例する手数で済む。
  def period_length_within(modulus, step)
    baby = {} # 10^j mod modulus => j (0 <= j < step)
    power = 1
    step.times do |j|
      baby[power] = j
      power = power * 10 % modulus
      return j + 1 if power == 1
    end
    giant_steps(baby, power, modulus, step)
  end

  # stride = 10^step mod modulus として、10^(i * step) ≡ 10^j となる最初の i を探し、
  # L = i * step - j を返す (i <= step)。見つからなければ nil。
  def giant_steps(baby, stride, modulus, step)
    giant = stride
    1.upto(step) do |i|
      j = baby[giant]
      return (i * step) - j if j

      giant = giant * stride % modulus
    end
    nil
  end

  # 0 <= num < 10^width の num を、先頭を 0 で埋めた width 桁の数字の配列にする。
  def int_to_digits(num, width)
    return [] if width.zero?

    num.to_s.rjust(width, '0').tr(DIGIT_CHARS, DIGIT_BYTES).bytes
  end

  # 数字の配列を文字列にする (例: [1, 4, 2] => "142")。
  def digits_to_s(digits)
    digits.pack('C*').tr(DIGIT_BYTES, DIGIT_CHARS)
  end
end
