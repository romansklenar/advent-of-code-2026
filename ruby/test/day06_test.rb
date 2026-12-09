# frozen_string_literal: true

require_relative "test_helper"

class Day06Test < AdventOfCode::DayTest
  day 6

  # The example grid as drawn in the puzzle, and the anchors the puzzle gives for it.
  EXAMPLE_GRID = [[4, 9, 2], [1, 6, 5], [3, 8, 7]].freeze
  EXAMPLE_ANCHORS = { 1 => [11, 20], 2 => [10, 22], 3 => [12, 20] }.freeze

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

  def test_a_single_light_is_its_own_middle
    assert_part 1, 5, "5-\n"
  end

  def test_no_middle_without_an_odd_square
    random = Random.new(7)
    inputs = [random_grid(random, 2).first, random_grid(random, 4).first, "", "1-2\n2-3\n"]

    inputs.each { |input| assert_part 1, nil, input }
  end

  def test_missing_lights
    assert_location nil, example, EXAMPLE_ANCHORS, 10
    assert_location nil, example, EXAMPLE_ANCHORS.merge(10 => [0, 0]), 7
    assert_location nil, "", EXAMPLE_ANCHORS, 7
  end

  def test_anchors_that_fit_no_orientation
    twice_as_far = EXAMPLE_ANCHORS.merge(2 => [9, 24])

    assert_location nil, example, twice_as_far, 7
  end

  def test_anchors_in_a_line
    # 4, 1 and 3 form the left column: mirroring along it keeps them in place. The lights on that
    # line still have one answer, the others have two.
    column = { 4 => [0, 0], 1 => [0, 1], 3 => [0, 2] }

    assert_location "0,1", example, column, 1
    assert_location nil, example, column, 6
  end

  def test_tolerates_blank_lines_spaces_and_crlf
    input = "\r\n#{example.gsub("\n", "\r\n  \r\n")}\r\n \r\n"

    assert_part 1, 6, input
    assert_location "12,22", input, EXAMPLE_ANCHORS, 7
  end

  def test_both_versions_find_the_true_spot_on_random_grids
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

  # Both versions put `target` at `expected` ("x,y" or nil) when the anchors are where `anchors` says.
  def assert_location(expected, input, anchors, target)
    %i[locate locate_naive].each { |method| assert_answer expected, method, input, anchors, target }
  end

  # A side x side grid of distinct random IDs (always including 1, 2 and 3), written the way the
  # puzzle does: every wire once, from a random end, lines shuffled.
  def random_grid(random, side)
    ids = ([1, 2, 3] + (4..(side * side * 4)).to_a.sample(side * side, random: random)).first(side * side)
    grid = ids.shuffle(random: random).each_slice(side).to_a
    lines = wires_of(grid).group_by { |wire| wire.shuffle!(random: random).first }.map do |light, wires|
      "#{light}-#{wires.map(&:last).join(',')}"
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
    grid.each_with_index.flat_map { |row, y| row.each_with_index.map { |light, x| [light, [x, y]] } }.to_h
  end

  def in_a_line?((ax, ay), (bx, by), (cx, cy)) = (bx - ax) * (cy - ay) == (by - ay) * (cx - ax)

  # Anchors 1, 2, 3 under a random orientation and shift, a random target and where it truly lands.
  def random_orientation(random, spots)
    matrix = solution::ORIENTATIONS.sample(random: random)
    shift = [random.rand(-50..50), random.rand(-50..50)]
    land = ->(light) { solution.add(solution.turn(matrix, spots[light]), shift) }
    target = spots.keys.sample(random: random)
    [[1, 2, 3].to_h { |light| [light, land.call(light)] }, target, land.call(target).join(",")]
  end
end
