# frozen_string_literal: true

require_relative "test_helper"

class Day09Test < AdventOfCode::DayTest
  day 9

  # Written out again, independently of the solution, for checking repaired boards.
  LINKS = { "|" => "NS", "-" => "EW", "F" => "SE", "7" => "SW", "L" => "NE", "J" => "NW" }.freeze
  COST = { "|" => 2, "-" => 3, "F" => 5, "7" => 7, "L" => 11, "J" => 13 }.freeze
  STEP = { "N" => [-1, 0], "E" => [0, 1], "S" => [1, 0], "W" => [0, -1] }.freeze
  BACK = { "N" => "S", "E" => "W", "S" => "N", "W" => "E" }.freeze
  TILE = LINKS.to_h { |tile, dirs| [dirs.chars.sort.join, tile] }.freeze # by sorted directions

  def test_part_one_examples
    assert_part 1, 290_521, example
    assert_part 1, 50_104, example(2)
    assert_part 1, 1_853_455, example(3)
  end

  def test_part_two_examples
    assert_part 2, 662_985, example
    assert_part 2, 50_104, example(2)
    assert_part 2, 2_663_193, example(3)
  end

  def test_deduced_board_matches_the_puzzle
    assert_equal <<~BOARD.chomp, solution::Board.new(example).deduce.to_s
      F-7#F7
      L.....
      F..JF.
      L..7..
      F.....
      L-J#LJ
    BOARD
  end

  def test_repaired_boards_are_single_loops
    [example, example(2), example(3)].each { |board| assert_repaired board }
  end

  def test_repaired_real_input_is_a_single_loop
    assert_repaired input
  end

  def test_part_one_counts_only_deduced_tiles
    # On an empty 4 × 4 board only the corners are forced: F, 7, L and J.
    expected = (5 * 1) + (7 * 3001) + (11 * 4) + (13 * 3004)

    assert_part 1, expected, "....\n" * 4
  end

  def test_contradictory_boards_have_no_answer
    {
      "a trace leaving the board" => "-.\n..",
      "a trace into an obstruction" => "...\n.-#\n...",
      "a third link" => "...\nF|.\n...",
      "a link that was already cut" => "....\n.|-.\n....",
      "fewer than two options" => "#.#\n..."
    }.each_value do |board|
      assert_part 1, nil, board
      assert_part 2, nil, board
    end
  end

  def test_boards_without_a_single_loop
    assert_part 1, 174_244, "......\n.F7...\n.LJ...\n......" # part one is fine

    {
      "two separate loops" => "F7F7\nLJLJ",
      "odd number of tiles" => "...\n...\n...",
      "a closed loop that leaves tiles out" => "......\n.F7...\n.LJ...\n......"
    }.each_value { |board| assert_part 2, nil, board }
  end

  # Part two needs the one loop: a board that allows several has no answer.
  def test_several_loops_have_no_answer
    assert_part 2, 5 + (7 * 1001) + (11 * 2) + (13 * 1002), "..\n.." # only F7 / LJ fits
    assert_part 2, nil, "....\n" * 4
    assert_equal 2, solution::Circuit.new("....\n" * 4).repairs(2).size
  end

  def test_only_obstructions
    assert_part 1, 0, "##\n##\n" # nothing to print
    assert_part 2, nil, "##\n##\n" # no loop at all
  end

  def test_tolerates_blank_lines_and_crlf
    board = "#{example(2).gsub("\n", "\r\n")}\r\n\r\n"

    assert_part 1, 50_104, board
    assert_part 2, 50_104, board
  end

  def test_malformed_boards_raise
    ["", "\n\n", "F-7\n|#\nL-J", "F-7\n|X|\nL-J"].product([1, 2]).each do |board, part|
      assert_part_raises part, board
    end
  end

  def test_optimised_matches_naive_on_random_loops
    random = Random.new(2026)
    guessed = 0
    ambiguous = 0
    120.times do
      drawn = random_loop(random, random.rand(1..5), random.rand(1..5))
      board = hide(drawn, random, [0, 0.3, 0.6, 0.8, 0.95].sample(random:))

      assert_versions_agree board
      if solution::Circuit.new(board).repairs(2).one?
        assert_repaired board
      else # the drawn loop is one of several: no answer
        assert_part 2, nil, board
        ambiguous += 1
      end
      guessed += 1 if solution::Circuit.new(board).deduce.to_s.include?(".")
    end

    assert_operator guessed, :>, 10, "the random boards should also exercise the backtracking"
    assert_predicate ambiguous, :positive?, "some random boards should allow several loops"
  end

  private

  # A random loop through every free tile: 2 × 2 blocks, each a tiny loop of its own, merged
  # along a random spanning tree (depth-first). Blocks the tree does not reach are obstructions.
  # Tiles are built as sorted direction strings ("ES" for F), then drawn as rows.
  def random_loop(random, block_rows, block_columns)
    blocks = (0...block_rows).to_a.product((0...block_columns).to_a)
    free = blocks.reject { random.rand < 0.2 }
    reached = []
    bridges = []
    grow_tree(free.sample(random:) || blocks.first, free, reached, bridges, random)
    links = Array.new(2 * block_rows) { Array.new(2 * block_columns, "") }
    reached.each { |block| lay_block(links, block) }
    bridges.each { |pair| merge_blocks(links, *pair) }
    links.map { |row| row.map { |dirs| TILE.fetch(dirs, "#") }.join }
  end

  def grow_tree(block, free, reached, bridges, random)
    reached << block
    adjacent = free.select { |other| (other[0] - block[0]).abs + (other[1] - block[1]).abs == 1 }
    adjacent.shuffle(random:).each do |other|
      next if reached.include?(other)

      bridges << [block, other].sort
      grow_tree(other, free, reached, bridges, random)
    end
  end

  def lay_block(links, (row, column))
    { [0, 0] => "SE", [0, 1] => "SW", [1, 0] => "NE", [1, 1] => "NW" }.each do |(down, right), dirs|
      toggle(links, (2 * row) + down, (2 * column) + right, dirs)
    end
  end

  # Joins two neighbouring block loops into one: the two facing sides become two bridges.
  def merge_blocks(links, (row, column), (other_row, _other_column))
    top = 2 * row
    left = 2 * column
    if other_row == row # side by side
      toggle(links, top, left + 1, "SE")
      toggle(links, top + 1, left + 1, "NE")
      toggle(links, top, left + 2, "SW")
      toggle(links, top + 1, left + 2, "NW")
    else # one above the other
      toggle(links, top + 1, left, "ES")
      toggle(links, top + 1, left + 1, "WS")
      toggle(links, top + 2, left, "EN")
      toggle(links, top + 2, left + 1, "WN")
    end
  end

  # Flips the given directions of one tile: links present are removed, missing ones added.
  def toggle(links, row, column, dirs)
    old = links[row][column].chars
    flip = dirs.chars
    links[row][column] = ((old - flip) + (flip - old)).sort.join
  end

  def hide(rows, random, share)
    rows.map { |row| row.gsub(/[^#]/) { |tile| random.rand < share ? "." : tile } }.join("\n")
  end

  # Checks part two's board for `board` without trusting the solution's own rules: obstructions
  # and known traces are kept, every free tile links two neighbours that link back, one walk
  # visits every free tile, and the print time adds up.
  def assert_repaired(board)
    repairs = solution::Circuit.new(board).repairs(2)

    assert_equal 1, repairs.size, "the loop must be unique"
    repaired = repairs.first.to_s.split("\n").map(&:chars)
    free = assert_keeps_given(board.split.map(&:chars), repaired)
    free.each { |tile| assert_links_back repaired, tile }
    assert_equal free.size, loop_length(repaired, free.first) unless free.empty?
    assert_answer print_time(repaired), :part_two, board
  end

  # The free tiles of the given board, after checking that the repaired one kept every given tile.
  def assert_keeps_given(given, repaired)
    given.each_with_index.flat_map do |row, y|
      row.each_with_index.filter_map do |tile, x|
        assert_equal tile, repaired[y][x], "(#{y}, #{x}) was given" unless tile == "."
        [y, x] unless tile == "#"
      end
    end
  end

  def assert_links_back(rows, tile)
    LINKS.fetch(rows.dig(*tile)).each_char do |dir|
      row, column = neighbour(tile, dir)
      other = rows.dig(row, column) if row >= 0 && column >= 0

      assert_includes LINKS.fetch(other, ""), BACK[dir], "#{tile} links #{dir} to #{other.inspect}"
    end
  end

  def loop_length(rows, start)
    previous = nil
    tile = start
    1.step do |length|
      following = LINKS.fetch(rows.dig(*tile)).chars.map { |dir| neighbour(tile, dir) }.find { it != previous }
      return length if following == start

      previous = tile
      tile = following
    end
  end

  def neighbour((row, column), dir) = [row + STEP[dir][0], column + STEP[dir][1]]

  def print_time(rows)
    rows.each_with_index.sum do |row, y|
      row.each_with_index.sum { |tile, x| COST.fetch(tile, 0) * (1 + y + (1000 * x)) }
    end
  end
end
