# frozen_string_literal: true

require_relative "test_helper"

class Day01Test < AdventOfCode::DayTest
  day 1

  def test_examples
    assert_part 1, 186_276, example
    assert_part 2, 193_050, example
  end

  def test_ties_go_to_the_smaller_id
    # 7 and 9 both occur twice, 3 and 5 once.
    input = "9\n7\n9\n7\n5\n3\n1\n1\n1\n"

    assert_part 1, 1 * 7 * 9, input
    assert_part 2, 3 * 5 * 7, input
  end

  def test_needs_three_distinct_ids
    ["5\n5\n6\n", ""].product([1, 2]).each { |input, part| assert_part part, nil, input }
  end

  def test_tolerates_blank_lines_and_crlf
    input = "4\r\n\r\n4\r\n2\r\n3\r\n"

    assert_part 1, 24, input
    assert_part 2, 24, input
  end

  def test_rejects_words
    assert_part_raises 1, "1\n2\nx\n3\n"
    assert_part_raises 2, "1\n2\nx\n3\n"
  end

  def test_huge_and_negative_ids
    # Far apart IDs: the fast version counts them in a Hash instead of a huge Array.
    input = "#{10**18}\n#{10**18}\n-7\n-7\n-7\n5\n3\n"

    assert_part 1, -7 * (10**18) * 3, input
    assert_part 2, 3 * 5 * (10**18), input
    assert_versions_agree "-3\n-2\n-2\n-1\n-1\n-1\n"
  end

  def test_optimised_matches_naive_on_random_inputs
    random = Random.new(2026)
    200.times do
      # Sometimes a few IDs far apart, so both the Array and the Hash counting of part_*_fast run.
      ids = Array.new(random.rand(3..300)) { random.rand(1..random.rand(3..1_000)) }
      ids.concat(Array.new(random.rand(1..3)) { random.rand(10**9) }) if random.rand < 0.3

      assert_versions_agree ids.join("\n")
    end
  end
end
