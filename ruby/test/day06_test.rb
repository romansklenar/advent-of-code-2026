# frozen_string_literal: true

require_relative "test_helper"

class Day06Test < AdventOfCode::DayTest
  day 6

  # The example grid as drawn in the puzzle, and the anchors the puzzle gives for it.
  EXAMPLE_GRID = [[4, 9, 2], [1, 6, 5], [3, 8, 7]].freeze
  EXAMPLE_ANCHORS = { 1 => Complex(11, 20), 2 => Complex(10, 22), 3 => Complex(12, 20) }.freeze

  def test_part_one_example
    assert_part 1, 6, example
  end

  def test_example_with_its_own_anchors
    assert_location "12,22", example, EXAMPLE_ANCHORS, 7
  end

  def test_example_places_every_light
    # With these anchors the drawing's row r and column c land on x = r + 10, y = c + 20.
    EXAMPLE_GRID.each_with_index do |row, r|
      row.each_with_index { |light, c| assert_location "#{r + 10},#{c + 20}", example, EXAMPLE_ANCHORS, light }
    end
  end

  def test_real_anchors_do_not_fit_the_example
    # Lights 1 and 3 are neighbours in the example, but the real anchors put them far apart.
    assert_part 2, nil, example
  end

  def test_part_one_on_bigger_grids
    random = Random.new(6)
    [3, 5, 9, 41].each do |side|
      input, grid = random_grid(random, side)

      assert_part 1, middle_of(grid), input
    end
  end

  def test_no_middle_without_an_odd_side
    random = Random.new(7)
    inputs = [random_grid(random, 2).first, random_grid(random, 4).first, "", "\r\n \n"]

    inputs.each { |input| assert_part 1, nil, input }
  end

  # The full grid check: the wiring must be exactly an n x n grid (as in the shared reference,
  # ../docs/algorithms.md), else an ArgumentError, never a guess. Not the best variant's contract:
  # it trusts the input to be a grid (docs/day06.md, "Best variant").
  def test_rejects_wirings_that_are_not_a_grid
    [
      "1-2\n2-3\n", # a path: three lights are no square
      "5-\n", "5\n", "1-2,\n", "1-x\n", "1-1\n", # malformed lines
      "#{example}\n4-2", # a square count of lights, one wire too many
      example.sub("9-2,4", "9-2"), # one wire too few
      "1-2,3\n4-2,3\n5-6,7\n8-6,7", # 8 lights in two squares
      "1-2,4\n2-3,5\n3-6\n4-5,7\n5-6,8\n6-9\n7-8\n8-9\n1-9", # a 3x3 grid plus a wire across
      "1-2,4\n2-3,5\n3-6\n4-5,7\n5-6\n6-9\n7-8\n8-9\n1-9" # as many wires, one of them across
    ].product([1, 2]).each { |input, part| assert_part_raises part, input, best: false }
  end

  def test_missing_lights
    assert_location nil, example, EXAMPLE_ANCHORS, 10
    assert_location nil, example, EXAMPLE_ANCHORS.merge(10 => Complex(0, 0)), 7
    assert_location nil, "", EXAMPLE_ANCHORS, 7
  end

  def test_anchors_that_fit_no_orientation
    twice_as_far = EXAMPLE_ANCHORS.merge(2 => Complex(9, 24))

    assert_location nil, example, twice_as_far, 7
  end

  def test_anchors_in_a_line
    # 4, 1 and 3 form the left column: mirroring along it keeps them in place. The lights on that
    # line still have one answer, the others have two.
    column = { 4 => Complex(0, 0), 1 => Complex(0, 1), 3 => Complex(0, 2) }

    assert_location "0,1", example, column, 1
    assert_location nil, example, column, 6
  end

  def test_tolerates_blank_lines_spaces_and_crlf
    input = "\r\n#{example.gsub("\n", "\r\n  \r\n")}\r\n \r\n"

    assert_part 1, 6, input
    assert_location "12,22", input, EXAMPLE_ANCHORS, 7
  end

  # The puzzle names each wire once, but nothing breaks if a wire comes from both ends (`1-2` and
  # `2-1`), twice in one list (`1-2,2`) or on a repeated line: the corner and edge tests count wires.
  def test_tolerates_wires_listed_twice
    from_the_other_end = "8-7\n9-6\n8-6\n4-1\n6-1\n7-5\n6-5\n2-5\n2-9\n4-9\n1-3\n3-8"
    first_wire_twice = example.gsub(/-(\d+)/, '-\\1,\\1') # 7-8,8 and so on
    [[example, from_the_other_end].join("\n"), [example, example].join("\n"), first_wire_twice].each do |input|
      assert_part 1, 6, input
      assert_location "12,22", input, EXAMPLE_ANCHORS, 7
    end

    input, grid = random_grid(Random.new(8), 9, both_ends: true)

    assert_part 1, middle_of(grid), input
  end

  def test_finds_the_true_spot_on_random_grids
    random = Random.new(2026)
    60.times do
      input, grid = random_grid(random, random.rand(3..15))
      spots = spots_of(grid)
      redo if in_a_line?(*spots.values_at(1, 2, 3))

      anchors, target, expected = random_orientation(random, spots)

      assert_location expected, input, anchors, target
      assert_part 1, middle_of(grid), input
    end
  end

  private

  # `locate` (and `locate_best`) put `target` at `expected` ("x,y" or nil) when the anchors are
  # where `anchors` says.
  def assert_location(expected, input, anchors, target)
    assert_answer expected, :locate, input, anchors, target
    assert_answer expected, :locate_best, input, anchors, target
  end

  # A side x side grid of distinct random IDs (always including 1, 2 and 3), written the way the
  # puzzle does: every wire once, from a random end, lines shuffled. `both_ends:` lists every wire
  # from both of its ends instead.
  def random_grid(random, side, both_ends: false)
    ids = ([1, 2, 3] + (4..(side * side * 4)).to_a.sample(side * side, random: random)).first(side * side)
    grid = ids.shuffle(random: random).each_slice(side).to_a
    wires = wires_of(grid).map { |wire| wire.shuffle(random: random) }
    wires += wires.map(&:reverse) if both_ends
    lines = wires.group_by(&:first).map do |light, from_light|
      "#{light}-#{from_light.map(&:last).join(',')}"
    end
    [lines.shuffle(random: random).join("\n"), grid]
  end

  # Every pair of neighbours once, as [light, light].
  def wires_of(grid)
    across = grid.flat_map { |row| row.each_cons(2).to_a }
    down = grid.transpose.flat_map { |column| column.each_cons(2).to_a }
    across + down
  end

  def middle_of(grid) = (grid[grid.size / 2][grid.size / 2] if grid.size.odd?)

  def spots_of(grid)
    grid.each_with_index.flat_map { |row, y| row.each_with_index.map { |light, x| [light, Complex(x, y)] } }.to_h
  end

  # The cross product of the two steps from the first spot is zero.
  def in_a_line?(first, second, third) = ((second - first).conj * (third - first)).imaginary.zero?

  # Anchors 1, 2, 3 under a random orientation and shift, a random target and where it truly lands.
  def random_orientation(random, spots)
    orientation = solution::ORIENTATIONS.sample(random: random)
    shift = Complex(random.rand(-50..50), random.rand(-50..50))
    land = ->(light) { solution.orient(spots[light], orientation) + shift }
    target = spots.keys.sample(random: random)
    [[1, 2, 3].to_h { |light| [light, land.call(light)] }, target, land.call(target).rect.join(",")]
  end
end
