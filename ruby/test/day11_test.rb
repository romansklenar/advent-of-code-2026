# frozen_string_literal: true

require_relative "test_helper"

class Day11Test < AdventOfCode::DayTest
  day 11

  # The 40 locations the puzzle lists for its example.
  EXAMPLE_LOCATIONS = [
    412, 415, 416, 421, 422, 423, 424, 429, 430, 433, 438, 441, 442, 447, 448, 449, 450, 455, 456, 459,
    460, 463, 464, 469, 470, 471, 472, 477, 478, 481, 486, 489, 490, 495, 496, 497, 498, 503, 504, 507
  ].freeze

  def test_examples
    assert_part 1, 3545, example
    assert_part 2, 40, example
  end

  def test_single_instructions_from_the_puzzle_text
    assert_equal 8, run_on(11, "acc = acc + -3")
    assert_equal 85, run_on(8, "acc = 93 - acc")
    assert_equal 100, run_on(90, "acc = acc + 10 if acc < 100")
    assert_equal 100, run_on(100, "acc = acc + 10 if acc < 100")
    assert_equal 5, run_on(5, "acc = acc + 10 if acc > 5")
    assert_equal 16, run_on(6, "acc = acc + 10 if acc > 5")
  end

  def test_example_locations_by_brute_force
    program = solution.program(example)

    assert_equal(EXAMPLE_LOCATIONS, (-20_000..20_000).select { |x| execute(program, x) == 2026 })
  end

  def test_an_empty_program_keeps_the_item_number
    assert_part 1, 2026, ""
    assert_part 2, 1, "\n\n"
  end

  def test_preimages_can_be_none_one_or_two
    # Values <= 0 stay <= 0 and values in 1..2026 end negative: nothing gives 2026.
    assert_part 2, 0, "acc = 0 - acc if acc > 0\nacc = acc + 2026\nacc = 0 - acc if acc > 0\n"
    # Only 2026 itself (skipped); the mirror image of 2026 is 2026 again, which does not run.
    assert_part 2, 1, "acc = 4052 - acc if acc < 0\n"
    # 2026 skipped (not below 2020) and 2016 shifted (below 2020).
    assert_part 2, 2, "acc = acc + 10 if acc < 2020\n"
  end

  def test_a_seam_merges_ranges_that_meet_at_the_cut
    # x < 0 is shifted up by 1, x >= 0 stays: -1 and 0 both give 0; adding 2026 makes both 2026.
    assert_part 2, 2, "acc = acc + 1 if acc < 0\nacc = acc + 2026\n"
  end

  def test_tolerates_blank_lines_crlf_and_spaces_around_lines
    assert_part 1, 3545, example.gsub("\n", "\r\n\r\n")
    assert_part 2, 40, example.lines.map { "  #{it.chomp}  \n" }.join
  end

  def test_rejects_malformed_input
    ["acc = acc - 5", "acc = 5 + acc", "acc = acc + 5 if acc <= 3", "acc = acc + 5 if acc == 3",
     "acc = acc + 5 if", "acc = acc + x", "acc += 5", "acc = acc + 5 junk", "bcc = bcc + 5"]
      .product([1, 2]).each { |line, part| assert_part_raises part, "acc = acc + 1\n#{line}\n" }
  end

  def test_part_two_matches_brute_force_on_random_programs
    random = Random.new(11)
    counts = Array.new(200) do
      lines = random_program(random)
      program = solution.program(lines.join("\n"))
      window = 2026 + program.sum { it.constant.abs } # |acc| shrinks by at most |constant| per step
      expected = (-window..window).count { |x| execute(program, x) == 2026 }

      assert_part 2, expected, lines.join("\n")
      expected
    end

    # Seed 11 gives counts 0 to 4: programs without preimages and with several, not just one.
    assert_equal (0..4).to_a, counts.uniq.sort
  end

  def test_versions_agree_on_large_random_programs
    random = Random.new(2026)
    20.times { assert_versions_agree random_program(random, size: 60, scale: 10**12).join("\n") }
  end

  # Like the other ports' checked 64-bit integers: a number, a value of acc or the window of
  # inputs beyond 64 bits is Unsupported.
  def test_numbers_beyond_64_bits_are_unsupported
    max = AdventOfCode::Int64::MAX
    assert_part_raises 1, "acc = acc + #{max + 1}\n", AdventOfCode::Unsupported
    assert_part_raises 1, "acc = acc + #{max}\n", AdventOfCode::Unsupported
    # The window of inputs that might reach 2026 ends beyond 64 bits (the naive version needs none).
    assert_raises(AdventOfCode::Unsupported) { solution.part_two("acc = acc + #{max - 2026}\n") }
    assert_part 1, max, "acc = acc + #{max - 2026}\n"
  end

  private

  def run_on(acc, line) = execute(solution.program(line), acc)
  def execute(program, acc) = program.reduce(acc) { |value, instruction| instruction.run(value) }

  # Small constants and thresholds near 2026 or -2026 (a mirror flips the sign), so that
  # conditions really split and preimages often exist, while the brute-force window stays small.
  def random_program(random, size: random.rand(1..10), scale: 40)
    Array.new(size) do
      constant = random.rand(-scale..scale)
      instruction = random.rand(2).zero? ? "acc = acc + #{constant}" : "acc = #{constant} - acc"
      threshold = ([2026, -2026].sample(random:) + random.rand(-scale..scale))
      condition = [nil, "<", ">"].sample(random:)
      condition ? "#{instruction} if acc #{condition} #{threshold}" : instruction
    end
  end
end
