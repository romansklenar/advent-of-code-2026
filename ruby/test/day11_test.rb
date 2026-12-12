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

  # The sets from a single start value stay small in random programs, so the clipping and seam
  # code is also checked here on a hand-written list: cuts below, inside, at the ends of, between
  # and above the ranges.
  def test_clipping_a_sorted_list_at_every_kind_of_cut
    ranges = [1..3, 6..6, 9..12]
    expectations = {
      0 => [[], ranges], 1 => [[1..1], [1..3, 6..6, 9..12]], 2 => [[1..2], [2..3, 6..6, 9..12]],
      3 => [[1..3], [3..3, 6..6, 9..12]], 4 => [[1..3], [6..6, 9..12]], 6 => [[1..3, 6..6], [6..6, 9..12]],
      10 => [[1..3, 6..6, 9..10], [10..12]], 12 => [ranges, [12..12]], 13 => [ranges, []]
    }
    expectations.each do |cut, (up_to, from)|
      assert_equal [up_to, from], [solution.up_to(ranges, cut), solution.from(ranges, cut)], cut
      bounds = flat(ranges)

      assert_equal [flat(up_to), flat(from)],
                   [solution.bounds_up_to(bounds, cut), solution.bounds_from(bounds, cut)], cut
    end
    %i[up_to from bounds_up_to bounds_from].each { |helper| assert_empty solution.public_send(helper, [], 5) }
  end

  def test_side_by_side_joins_only_ranges_that_touch
    assert_equal [1..9], solution.side_by_side([1..3], [4..9])
    assert_equal [1..2, 4..9], solution.side_by_side([1..2], [4..9])
    assert_equal [1..2, 5..12], solution.side_by_side([1..2, 5..7], [8..12])
    assert_equal [4..9], solution.side_by_side([], [4..9])
    assert_equal [1..3], solution.side_by_side([1..3], [])
    assert_equal [1, 9], solution.joined([1, 3], [4, 9])
    assert_equal [1, 2, 4, 9], solution.joined([1, 2], [4, 9])
    assert_equal [], solution.joined([], [])
  end

  # One backward step on wide random sets: the concatenating step (with ranges and, for a
  # condition, with flat bounds) must give what the naive undo + sort + merge gives.
  def test_one_step_matches_the_naive_step_on_random_range_sets
    random = Random.new(7)
    500.times do
      ranges = random_ranges(random)
      instruction = random_instruction(random, near: ranges.first.begin..ranges.last.end, sides: [:lower, :upper, nil])
      expected = solution.normalise(ranges.flat_map { instruction.preimage_pieces(it) })

      assert_equal expected, solution.preimage(instruction, ranges), instruction.inspect
      next unless instruction.side # part_two_fast leaves unconditional instructions to its Frame

      assert_equal flat(expected), solution.preimage_fast(instruction, flat(ranges)), instruction.inspect
    end
  end

  # A frame (part_two_fast) stores value = sign * stored + offset; a translated instruction on stored values
  # must do what the original does on the real values, on both sides of the cut.
  def test_a_translated_instruction_acts_like_the_original
    random = Random.new(3)
    300.times do
      frame = AdventOfCode::Day11::Frame.new([1, -1].sample(random:), random.rand(-1_000..1_000))
      instruction = random_instruction(random, near: -2_000..2_000)
      translated = frame.translate(instruction)
      [*(translated.cut - 2)..(translated.cut + 2), random.rand(-3_000..3_000)].each do |stored|
        assert_equal instruction.run(real(frame, stored)), real(frame, translated.run(stored)),
                     [frame, instruction, stored].inspect
      end
    end
  end

  private

  def run_on(acc, line) = execute(solution.program(line), acc)
  def execute(program, acc) = program.reduce(acc) { |value, instruction| instruction.run(value) }

  def real(frame, stored) = (frame.sign * stored) + frame.offset
  def flat(ranges) = ranges.flat_map { [it.begin, it.end] }

  # Sorted, disjoint, non-adjacent ranges of width 1 to 20 with gaps of 1 to 20.
  def random_ranges(random)
    start = random.rand(-100..100)
    Array.new(random.rand(1..8)) do
      range = start..(start + random.rand(0..19))
      start = range.end + random.rand(2..21)
      range
    end
  end

  # A shift or mirror (conditional unless `sides` includes nil) whose cut and constant land near `near`.
  def random_instruction(random, near:, sides: %i[lower upper])
    value = -> { random.rand((near.begin - 10)..(near.end + 10)) }
    mirror = random.rand(2).zero?
    constant = mirror ? value.call + value.call : random.rand(-30..30)
    side = sides.sample(random:)
    AdventOfCode::Day11::Instruction.new(mirror, constant, side, (value.call if side))
  end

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
