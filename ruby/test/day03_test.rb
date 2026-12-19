# frozen_string_literal: true

require_relative "test_helper"

class Day03Test < AdventOfCode::DayTest
  day 3

  # The maps from the puzzle text, row by row, with their number of grid-aligned squares.
  ALIGNED_EXAMPLES = {
    %w[#...# ..... ..... ..... #...#] => 1,
    %w[.#..# ..... ..... .#..# .....] => 1,
    %w[..... ..... .##.. .##.. .....] => 1,
    %w[#.### .##.# ##.## .#.#. .##.#] => 1,
    %w[#..# .##. .##. #..#] => 2,
    %w[#...# ..... ..#.# ..... #.#.#] => 2,
    %w[#...#.. ....... ..#...# ....... #...#.. ....... ..#...#] => 2,
    %w[.##.. .##.# ..... #.##. ..##.] => 2,
    %w[#.#.# ..... #.#.# ..... #.#.#] => 5,
    %w[##### ##### ##### ##### #####] => 30
  }.freeze

  # The maps from part two, with their number of squares at any rotation.
  ROTATED_EXAMPLES = {
    %w[#...# ..... ..... ..... #...#] => 1,
    %w[.#... ....# ..... #.... ...#.] => 1,
    %w[..#.. ..... #...# ..... ..#..] => 1,
    %w[....#.. ....... #...... ....... ......# ....... ..#....] => 1,
    %w[#..#..# ....... ....... #..#..# ....... ....... #..#..#] => 6,
    %w[..#.... ....#.. .#....# ...#... #....#. ..#.... ....#..] => 6,
    %w[#.### .##.# ##.## .#.#. .##.#] => 5,
    %w[####### ####### ####### ####### ####### ####### #######] => 196
  }.freeze

  def test_example_file
    # 3 x 3 trees: four small and one large aligned square, plus the tilted one through the
    # middles of the sides (the puzzle gives no part two number for this map).
    assert_part 1, 5, example
    assert_part 2, 6, example
  end

  def test_aligned_examples
    ALIGNED_EXAMPLES.each { |rows, squares| assert_part 1, squares, rows.join("\n") }
  end

  def test_rotated_examples
    ROTATED_EXAMPLES.each { |rows, squares| assert_part 2, squares, rows.join("\n") }
  end

  def test_full_grid_formulas
    # An n x n grid of trees has sum(k^2, k < n) aligned and n^2 (n^2 - 1) / 12 squares in all.
    (1..9).each do |n|
      input = Array.new(n, "#" * n).join("\n")
      aligned = (1...n).sum { it**2 }
      all = n * n * ((n * n) - 1) / 12

      assert_part 1, aligned, input
      assert_part 2, all, input
    end
  end

  def test_maps_without_squares
    ["", "#", "####", "#\n#\n#", "#.\n.#", "...\n...\n..."].product([1, 2]).each do |input, part|
      assert_part part, 0, input
    end
  end

  def test_corners_off_the_map_are_not_trees
    rows = %w[..# #..]

    assert solution.tree?(rows, 0, 2)
    refute solution.tree?(rows, 0, -1), "a negative column must not wrap to the row's end"
    refute solution.tree?(rows, 0, 3), "past the row's end"
    refute solution.tree?(rows, 2, 0), "below the map"
  end

  def test_tolerates_crlf_and_trailing_newline
    input = "##\r\n##\r\n"

    assert_part 1, 1, input
    assert_part 2, 1, input
  end

  def test_rejects_malformed_maps
    ["##\n#", "#.\n#x", "#o#"].product([1, 2]).each { |input, part| assert_part_raises part, input }
  end

  def test_optimised_matches_naive_on_random_maps
    random = Random.new(2026)
    100.times do
      input = random_map(random, height: random.rand(1..25), width: random.rand(1..25))

      assert_versions_agree input
      assert_operator solution.part_two(input), :>=, solution.part_one(input), input
    end
  end

  private

  def random_map(random, height:, width:)
    density = random.rand(0.05..0.6)
    Array.new(height) { Array.new(width) { random.rand < density ? "#" : "." }.join }.join("\n")
  end
end
