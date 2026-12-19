# frozen_string_literal: true

require_relative "test_helper"

class Day04Test < AdventOfCode::DayTest
  day 4

  COLORS = %w[r o y g b v].freeze

  def test_examples
    assert_part 1, 16, example
    assert_part 2, 16, example(2)
  end

  def test_min_period_of_single_barcodes
    { "rgbrgbrgbr" => 3, "?rv" => 2, "o??v???y" => 5, "??bg?v??" => 4, "??b?????" => 1, "???" => 1,
      "r" => 1, "rr" => 1, "rg" => 2 }.each { |barcode, period| assert_min_period period, barcode }
  end

  def test_every_multiple_of_the_period_counts
    # Shift 1 never compares two known colors here, but shift 2 (a multiple of 1) does.
    # In the second barcode the only conflicting distance is 99, so every divisor of 99 fails.
    assert_min_period 3, "r?g"
    assert_min_period 2, "r#{'?' * 98}g"
  end

  def test_part_two_period_spans_line_breaks
    input = "rgb\nyo\nvrgbyov?\ngby\n"

    assert_part 2, 6, input
  end

  def test_empty_document
    assert_part 1, 0, ""
    assert_part 2, nil, ""
    assert_part 2, nil, "\n\n"
  end

  def test_rejects_unknown_characters
    ["rgx", "rg\nr-g", "r g?\n#"].product([1, 2]).each { |input, part| assert_part_raises part, input }
  end

  def test_tolerates_whitespace_crlf_and_a_missing_final_newline
    input = "rgbrgbrgbr\r\n \r\n?rv\t\r\n???"

    assert_part 1, 3 + 2 + 1, input
    assert_part 2, 13, input
  end

  def test_optimised_matches_naive_on_random_barcodes
    random = Random.new(2026)
    300.times do
      barcodes = Array.new(random.rand(1..40)) { random_barcode(random, random.rand(1..12)) }

      assert_versions_agree barcodes.join("\n")
    end
  end

  # Random documents mostly fit a period only a little shorter than their whole length (265 of
  # the 300 above are shorter at all, rarely by much); repeating a short base gives small answers,
  # so the search really has to reject many periods before it accepts a small one.
  def test_optimised_matches_naive_on_periodic_documents
    random = Random.new(4)
    200.times do
      base = random_barcode(random, [1, 3, 10, 37].sample(random: random), unknown_share: 0)
      input = periodic_document(random, base)

      assert_versions_agree input
      assert_operator solution.part_two(input), :<=, base.size, input
    end
  end

  private

  def assert_min_period(expected, barcode)
    %i[min_period min_period_naive].each { |method| assert_answer expected, method, barcode }
  end

  # `base` repeated, most positions made unreadable, cut into lines of 1 to 8 characters.
  def periodic_document(random, base)
    document = Array.new(random.rand(1..300)) { |index| random.rand < 0.7 ? "?" : base[index % base.size] }
    document.join.scan(/.{1,#{random.rand(1..8)}}/).join("\n")
  end

  def random_barcode(random, length, unknown_share: random.rand)
    colors = COLORS.sample(random.rand(1..6), random: random)
    Array.new(length) { random.rand < unknown_share ? "?" : colors.sample(random: random) }.join
  end
end
