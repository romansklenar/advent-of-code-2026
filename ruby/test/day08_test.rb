# frozen_string_literal: true

require_relative "test_helper"

class Day08Test < AdventOfCode::DayTest
  day 8

  # The example seed after 11 steps, as the puzzle draws it.
  GROWN_EXAMPLE = "abcdeacbedccaedebcaecdebcaaccdebcdeaccdebbedeaccdeacbedeaccdceacbedeacc"

  def test_examples
    assert_part 1, "dceacbed", example
    assert_part 2, "edebcaac", example
  end

  def test_growing_follows_the_steps_of_the_example
    assert_equal "abcdea", solution.grown("abcde", 6)
    assert_equal "abcdeacb", solution.grown("abcde", 8)
    assert_equal "abcdeacbedc", solution.grown("abcde", 11)
    assert_equal GROWN_EXAMPLE, solution.grown("abcde", GROWN_EXAMPLE.size)
  end

  def test_tracing_matches_every_letter_and_window_of_the_example
    GROWN_EXAMPLE.each_char.with_index do |letter, position|
      assert_equal letter, solution.letter_at("abcde", position), position
      assert_equal letter, solution.letter_by_root("abcde", position), position
    end
    (0..GROWN_EXAMPLE.size).each do |from|
      (0..(GROWN_EXAMPLE.size - from)).each do |length|
        assert_equal GROWN_EXAMPLE[from, length], traced("abcde", from, length), [from, length]
      end
    end
  end

  def test_windows_at_the_very_start_and_inside_the_seed
    assert_part 1, "a", puzzle("abcde", 1, 1)
    assert_part 1, "bcd", puzzle("abcde", 2, 3)
    assert_part 1, "deacb", puzzle("abcde", 4, 5)
    assert_part 1, "", puzzle("abcde", 60, 0)
  end

  def test_a_one_letter_seed_stops_after_two_letters
    assert_part 1, "xx", puzzle("x", 1, 2)
    assert_part 1, nil, puzzle("x", 1, 3)
    assert_part 2, nil, puzzle("x", 1, 1)
  end

  def test_a_two_letter_seed_grows_forever
    assert_equal solution.grown("ab", 5_000)[4_000, 50], solution.part_one(puzzle("ab", 4_001, 50))
  end

  def test_tolerates_blank_lines_and_crlf
    input = "\r\nSeed: abcde\r\n\r\nPassword start: 60\r\nPassword length: 8\r\n\r\n"

    assert_part 1, "dceacbed", input
    assert_part 2, "edebcaac", input
  end

  def test_length_is_decimal_even_with_a_leading_zero
    input = puzzle("abcde", 60, "08")

    assert_part 1, "dceacbed", input
  end

  def test_rejects_malformed_input
    ["", "Seed: abc\nPassword start: 0\nPassword length: 3\n", "Seed: abc\nPassword length: 3\n"]
      .product([1, 2]).each { |input, part| assert_part_raises part, input }
  end

  def test_tracing_matches_a_grown_text_on_random_seeds
    random = Random.new(2026)
    20.times do
      seed = random_seed(random)
      grown = solution.grown(seed, 20_000)
      50.times do
        from = random.rand(grown.size - 300)
        length = random.rand(0..300)

        assert_equal grown[from, length], traced(seed, from, length), [seed, from, length]
        assert_equal grown[from], solution.letter_at(seed, from), [seed, from]
        assert_equal grown[from], solution.letter_by_root(seed, from), [seed, from]
      end
    end
  end

  # Ruby's Integers do not overflow, so a window may end beyond 64 bits. Part one only in the
  # reference: the naive one would grow the text that far.
  def test_a_window_beyond_64_bits
    input = "Seed: ab\nPassword start: 9223372036854775800\nPassword length: 9\n"
    password = solution.part_one(input)
    assert_equal 9, password.size
    assert_equal password[1..], solution.part_one(input.sub("800", "801"))[...8] # one letter further
    assert_part 2, solution.part_two(input), input
  end

  def test_optimised_matches_naive_on_random_inputs
    random = Random.new(8)
    200.times do
      assert_versions_agree puzzle(random_seed(random), random.rand(1..3_000), random.rand(0..40))
    end
  end

  # Far away the text cannot be grown, so this oracle finds blocks by binary search over the
  # triangular numbers (not the square root formula) and jumps until the grown prefix has the letter.
  def test_far_windows_match_an_independent_oracle
    random = Random.new(10**14)
    5.times do
      seed = random_seed(random)
      prefix = solution.grown(seed, 100_000)
      [10**12, (10**14) + 1_238, block_start(seed, 14_142_135) - 7].each do |from|
        expected = (from...(from + 20)).map { |position| oracle_letter(seed, prefix, position) }.join

        assert_equal expected, traced(seed, from, 20), [seed, from]
      end
    end
  end

  private

  def puzzle(seed, start, length) = "Seed: #{seed}\nPassword start: #{start}\nPassword length: #{length}\n"
  def traced(seed, from, length) = solution.password(solution::Window.new(seed, from, length))
  def random_seed(random) = Array.new(random.rand(2..8)) { ("a".."z").to_a.sample(random:) }.join

  # Where block k (appended by step k + 1) starts.
  def block_start(seed, block) = seed.size + (block * (block + 1) / 2)

  def oracle_letter(seed, prefix, position)
    while position >= prefix.size
      block = (0..position).bsearch { |k| block_start(seed, k + 1) > position }
      position = (2 * block) - (position - block_start(seed, block))
    end
    prefix[position]
  end
end
