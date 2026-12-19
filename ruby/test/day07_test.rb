# frozen_string_literal: true

require_relative "test_helper"

class Day07Test < AdventOfCode::DayTest
  day 7

  def test_example
    assert_part 1, "10185,13797", example
    assert_part 2, nil, example
  end

  def test_example_steps
    assert_location "10623,13546", example, :B
    assert_location "10501,13717", example, :D
    assert_location "10410,13777", example, :C
    assert_location nil, example, :G # an offset from H, which is never placed
  end

  # Our own example: X only appears as a neighbour, and P and Q describe each other.
  def test_second_example
    assert_part 1, "9,5", example(2)
    assert_part 2, "10,7", example(2)
  end

  def test_location_known_only_through_two_descriptions_of_a_neighbour
    # Neither W nor C is known, but both descriptions of W together say X = T.
    lines = ["W is between C and X", "T is at 4,6", "W is between C and T"]

    assert_location "4,6", lines, :X
    assert_location nil, lines, :W
  end

  def test_repeated_descriptions_and_cycles
    assert_location "3,3", ["A is at 1,1", "B is +2,+2 from A", "B is at 3,3"], :B
    assert_location "6,0", ["P is between Q and C", "Q is between P and T", "C is at 0,0", "T is at 9,0"], :Q
    assert_location nil, ["S is +1,+0 from T", "T is -1,+0 from S"], :S
  end

  def test_contradictions_anywhere_give_nil
    assert_location nil, ["SHOVEL is at 1,1", "SHOVEL is at 2,2"], :SHOVEL
    assert_location nil, ["SHOVEL is at 1,1", "A is at 0,0", "B is +1,+0 from A", "B is at 5,5"], :SHOVEL
    assert_location nil, ["SHOVEL is at 1,1", "Y is +1,+0 from Y"], :SHOVEL
  end

  def test_half_coordinates
    lines = ["A is at 0,0", "B is at 1,0", "M is between A and B", "C is at 0,0", "M is between C and X"]

    assert_location nil, lines, :M # 1/2,0 is no answer
    assert_location "1,0", lines, :X # but exact fractions on the way still lead to one
  end

  def test_parser_edge_cases
    assert_location "5,-7", "A is at 5,-7\r\n\r\nSHOVEL is between A and A\r\n", :SHOVEL
    assert_location "5,-7", ["A is at 5,-7", "A is +0,-0 from A", "SHOVEL is +0,+0 from A"], :SHOVEL
    assert_location "-2,9", ["LONGLOCATIONNAME is at -3,10", "SHOVEL is +1,-1 from LONGLOCATIONNAME"], :SHOVEL
    assert_location nil, "", :SHOVEL
  end

  def test_rejects_malformed_lines
    ["A is between B", "A is between B and C and D", "A is foo", "A is at 1", "A is at 1,2,3",
     "A is +1,+2 from", "A is +1 from B", "A at 1,2", "A is at 1,2 now", "A is at x,y"].each do |line|
      input = "SHOVEL is at 1,1\nX is at 2,2\n#{line}\n"

      assert_part_raises 1, input
      assert_part_raises 2, input
    end
  end

  # Built back to front, so every location is solved only once the anchor at the end arrives,
  # through a chain of 10 000 stale rows (a recursive update ran out of stack at ~3 500).
  # Naive Gauss-Jordan clears every new pivot from all earlier rows, quadratic on this chain
  # (0.5 s for 1 000 links), so it only gets the short one.
  def test_long_chain_in_reverse_order
    assert_answer "10000,20000", :locate, reverse_chain(10_000), :A10000
    assert_location "200,400", reverse_chain(200), :A200
  end

  # Like the other ports' checked 64-bit fractions: a coordinate, or a fraction met on the way,
  # beyond 64 bits is Unsupported.
  def test_numbers_beyond_64_bits_are_unsupported
    huge = "SHOVEL is at 9223372036854775808,0\nX is at 0,0"
    sum = "A is at 9223372036854775807,0\nSHOVEL is +1,+0 from A\nX is at 0,0"
    [huge, sum].product([1, 2]).each { |input, part| assert_part_raises part, input, AdventOfCode::Unsupported }
    assert_part 1, "9223372036854775807,0", "A is at 9223372036854775806,0\nSHOVEL is +1,+0 from A"
  end

  def test_optimised_matches_naive_on_random_inputs
    random = Random.new(2026)
    outcomes = Hash.new(0)
    300.times { compare_every_location(random_instructions(random), outcomes) }

    assert_operator outcomes[:placed], :>, 1_000
    assert_operator outcomes[:unknown], :>, 1_000
    assert_operator outcomes[:contradiction], :>, 100
  end

  private

  # Both versions must give `expected` for location `name` in `lines`.
  def assert_location(expected, lines, name)
    input = Array(lines).join("\n")
    %i[locate locate_naive].each { |method| assert_answer expected, method, input, name }
  end

  # "A<links> is +1,+2 from A<links - 1>" down to "A1 is +1,+2 from A0", then "A0 is at 0,0".
  def reverse_chain(links)
    (links.downto(1).map { |k| "A#{k} is +1,+2 from A#{k - 1}" } << "A0 is at 0,0").join("\n")
  end

  # The naive elimination runs once per input; every name's expected answer is read off its rows
  # the way `locate_naive` does, and the optimised `locate` has to agree for each name.
  def compare_every_location(input, outcomes)
    rows = solution.eliminate_naive(solution.equations(input))
    input.scan(/[A-Z]+/).uniq.each do |name|
      expected = naive_location(rows, name.to_sym)
      outcomes[outcome(rows, expected)] += 1

      assert_answer expected, :locate, input, name.to_sym
    end
  end

  def naive_location(rows, name)
    return unless rows

    row = rows[name]
    solution.coordinates(row.value) if row&.terms&.one?
  end

  def outcome(rows, answer)
    return :contradiction unless rows

    answer ? :placed : :unknown
  end

  # Lines describing locations with known true positions, in random order and direction:
  # extra (consistent) descriptions, cycles, never-described neighbours, half-way points and
  # now and then a contradiction.
  def random_instructions(random)
    names = ("AA".."ZZ").to_a.sample(random.rand(3..25), random: random)
    position = {}
    lines = names.flat_map { |name| describe(name, position, random) }
    lines << "#{names.sample(random: random)} is +1,+0 from #{names.sample(random: random)}" if random.rand < 0.1
    lines.shuffle(random: random).join("\n")
  end

  # Places `name` relative to the locations placed so far (`position`: name => true position).
  def describe(name, position, random)
    near, far = position.keys.sample(2, random: random)
    far ||= near
    kind = near ? random.rand(5) : 0
    position[name] = kind == 3 ? (position[near] + position[far]).quo(2) : random_point(random)
    lines = [first_line(kind, name, [near, far], position, random)]
    lines << offset_line(name, position.keys.sample(random: random), position, random) if near && random.rand < 0.3
    lines.compact
  end

  def first_line(kind, name, (near, far), position, random)
    case kind
    when 0 then "#{name} is at #{position[name].real},#{position[name].imaginary}"
    when 1, 2 then offset_line(name, near, position, random)
    when 3 then "#{name} is between #{near} and #{far}"
    else "#{name} is between #{near} and Q#{name}" # Q... is never described: solvable only backwards
    end
  end

  def random_point(random) = Complex(random.rand(-50..50), random.rand(-50..50))

  # "A is dx,dy from B", in either direction, when the difference is a whole offset.
  def offset_line(name, other, position, random)
    from, to = [name, other].shuffle(random: random)
    delta = position[to] - position[from]
    return unless delta.real.denominator == 1 && delta.imaginary.denominator == 1

    "#{to} is #{format('%+d,%+d', delta.real.to_i, delta.imaginary.to_i)} from #{from}"
  end
end
