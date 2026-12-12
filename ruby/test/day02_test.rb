# frozen_string_literal: true

require_relative "test_helper"

class Day02Test < AdventOfCode::DayTest
  day 2

  COLORS = %w[r o y g b v].freeze
  # The greedy order of part two: every red first, then the colours backwards round the cycle.
  GREEDY_ORDER = "rvbgyo"

  def test_part_one_examples
    assert_part 1, 16, example
    { "roygbv" => 11, "vbgyor" => 30, "vvvvvv" => 35 }.each do |program, distance|
      assert_part 1, distance, program
    end
  end

  def test_part_two_examples
    assert_part 2, 32, example(2)
    { "vrvbvg" => 33, "groovyyoyo" => 55, "roygbvroygbvroygbv" => 103 }.each do |program, distance|
      assert_part 2, distance, program
    end
  end

  def test_greedy_rearrangement_matches_the_puzzle
    assert_equal "rrbbyy", greedy_rearrangement("rybryb")
    assert_equal "rvvvbg", greedy_rearrangement("vrvbvg")
  end

  def test_part_two_is_part_one_of_the_greedy_rearrangement
    programs = (0..5).flat_map { |length| COLORS.repeated_permutation(length).map(&:join) }
    random = Random.new(2026)
    programs += Array.new(100) { Array.new(random.rand(0..500)) { COLORS.sample(random:) }.join }

    programs.each do |program|
      assert_equal solution.part_one(greedy_rearrangement(program)), solution.part_two(program), program
    end
  end

  def test_short_programs
    { "" => [0, 0], "r" => [6, 6], "rrr" => [18, 18], "o" => [1, 1], "v" => [5, 5], "vr" => [6, 11] }
      .each do |program, (one, two)|
        assert_part 1, one, program
        assert_part 2, two, program
      end
  end

  def test_ignores_whitespace_anywhere
    assert_part 1, 16, " ob\tbv\r\nb\n"
    assert_part 2, 32, "ryb\r\nryb\n"
  end

  def test_rejects_letters_that_are_not_colours
    %w[R roygbx roy-gbv].product([1, 2]).each { |program, part| assert_part_raises part, program }
  end

  def test_optimised_matches_naive_on_all_short_programs
    (0..5).each do |length|
      COLORS.repeated_permutation(length) { |letters| assert_versions_agree letters.join }
    end
  end

  def test_optimised_matches_naive_on_random_programs
    random = Random.new(2026)
    200.times do
      # A random subset of the colours, so programs without red or with a single colour occur too.
      palette = COLORS.sample(random.rand(1..6), random:)

      assert_versions_agree Array.new(random.rand(0..500)) { palette.sample(random:) }.join
    end
  end

  private

  # A test oracle for part two (the idea of another solver, ukdave): sort the letters into the
  # greedy order, then part one measures the rearranged program.
  def greedy_rearrangement(program) = program.chars.sort_by { |color| GREEDY_ORDER.index(color) }.join
end
