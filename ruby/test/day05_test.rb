# frozen_string_literal: true

require_relative "test_helper"

class Day05Test < AdventOfCode::DayTest
  day 5

  # Invented buttons covering every kind: leading zeros, `[*0]`, `[/0]`, digit replacements
  # with 0 on either side and multi-digit patterns (the general `gsub` path).
  POOL = %w[[3] [05] [12] [0] [*2] [*11] [*0] [/2] [/7] [/0] [bksp] [oct]
            [1->9] [0->8] [5->0] [12->3] [1->23] [00->7]].freeze

  def test_examples
    assert_part 1, 4268, example
    assert_part 2, 35_332_647, example
  end

  # Every press shown in the puzzle, through both the parsed buttons and the naive labels.
  def test_presses_from_the_statement
    {
      ["3", 0] => 3, ["3", 3] => 33, ["*11", 0] => 0, ["*11", 123] => 1353,
      ["/7", 118] => 16, ["/7", 16] => 2, ["1->8", 101] => 808, ["0->8", 0] => 8,
      ["oct", 123] => 173, ["oct", 173] => 255, ["bksp", 26] => 2, ["bksp", 2] => 0, ["bksp", 0] => 0,
      ["05", 3] => 305, ["05", 0] => 5, ["1->0", 10] => 0, ["12->3", 1212] => 33, ["1->23", 101] => 23_023
    }.each do |(label, value), expected|
      assert_equal expected, solution.button(label).press(value), "[#{label}] on #{value}"
      assert_equal expected, solution.press_label(label, value), "naive [#{label}] on #{value}"
    end
  end

  def test_single_digit_replacement_matches_gsub
    (0..9).to_a.repeated_permutation(2) do |from, to|
      fast = solution.button("#{from}->#{to}")
      general = AdventOfCode::Day05::Button.new(:replace, from.to_s, to.to_s)

      assert_equal :replace_digit, fast.action
      # Up to three digits covers every arrangement of `from` among the other digits.
      (0..999).each { |value| assert_equal general.press(value), fast.press(value), "[#{from}->#{to}] on #{value}" }
    end
  end

  def test_display_limit
    # 4096 doubles once to 8192; doubling again would need five digits.
    assert_part 2, 4096 + 8192, "[4096] [*2]"
    assert_part 2, 0, "[12345]"
    assert_part 1, 12_345 + 1_234_512_345 + 123_451_234_512_345, "[12345]"
  end

  def test_division_by_zero_does_nothing
    assert_part 1, 7 + 77 + 777, "[/0] [7]"
    assert_part 2, 7 + 77 + 777 + 7777, "[/0] [7]"
  end

  def test_buttons_that_never_leave_zero
    ["[bksp] [*5] [/3] [/0] [1->2]", ""].product([1, 2]).each { |input, part| assert_part part, 0, input }
  end

  def test_every_digit_reaches_the_whole_display
    digits = (0..9).map { |digit| "[#{digit}]" }.join(" ")

    assert_part 2, (0..9_999).sum, digits
  end

  def test_tolerates_newlines_and_crlf
    [example.tr(" ", "\n"), example.gsub(" ", "\r\n")].each do |input|
      assert_part 1, 4268, input
      assert_part 2, 35_332_647, input
    end
  end

  def test_rejects_unknown_buttons
    %w[[+1] [*] [/x] [1->] [OCT]].product([1, 2]).each { |input, part| assert_part_raises part, input }
  end

  def test_optimised_matches_naive_on_random_buttons
    random = Random.new(2026)
    inputs = Array.new(150) { POOL.sample(random.rand(1..6), random:).join(" ") } << POOL.join(" ")

    inputs.each { |input| assert_versions_agree input }
  end
end
