# frozen_string_literal: true

require_relative "test_helper"

class Day12Test < AdventOfCode::DayTest
  day 12

  def test_example
    assert_part 1, 19_472_200, example
  end

  def test_example_with_fewer_expansions_matches_the_puzzle_and_brute_force
    assert_part 1, 40, example, 0
    (0..2).each { |expansions| assert_part 1, brute_force(example, expansions), example, expansions }
  end

  def test_real_input_without_expansions_matches_brute_force
    assert_part 1, brute_force(input, 0), input, 0
  end

  def test_no_way_across
    walled = schematic("T" => [%w[TTT TTT TTT], %w[#.# ### #.#]])

    assert_part 1, nil, walled
    assert_part 1, nil, walled, 0
  end

  def test_a_one_cell_workshop_is_crossed_in_zero_steps
    assert_part 1, 0, schematic("T" => [%w[T], %w[.]])
  end

  # The model needs every block's only openings in the middle of its sides. An opening off the
  # middle that leads to another opening on the border (a corner, a door of two sides, or a
  # corridor to the middle door) is Unsupported; one that leads nowhere is harmless.
  def test_doors_off_the_middle
    [%w[..... #...# ..... ##.## ##.##], %w[#..## ##.## ..... ##.## ##.##]].each do |shape|
      assert_part_raises 1, framed(shape), AdventOfCode::Unsupported
    end
    dead_end = framed(%w[#.#.# ##### ..... ##.## ##.##])

    assert_part 1, brute_force(dead_end, 0), dead_end, 0
  end

  def test_tolerates_crlf_and_extra_blank_lines
    assert_part 1, 19_472_200, "\r\n#{example.gsub("\n\n", "\n\n\n").gsub("\n", "\r\n")}\r\n\r\n"
  end

  def test_rejects_malformed_schematics
    [
      "",
      schematic("a" => [%w[a], %w[.]]), # no room T
      schematic("T" => [%w[Tb TT], %w[.. ..]]), # unknown room b
      schematic("T" => [%w[TTT TT TTT], %w[... ... ...]]), # template not square
      schematic("T" => [%w[T], %w[... ... ...]]), # template and shape of different sizes
      schematic("T" => [%w[TT TT], %w[.. ..]]), # even: no middle
      schematic("T" => [%w[T], %w[x]]), # not a wall or floor
      "Room \"T\":\n\nT\n", # no shape
      "Room T:\n\nT\n\n.\n", # header without quotes
      "#{schematic('T' => [%w[T], %w[.]])}\n#{schematic('T' => [%w[T], %w[#]])}" # T twice
    ].each { |malformed| assert_part_raises 1, malformed }
  end

  # Random schematics must match the brute force unless the model refuses them. Even with doors
  # only in the middle of each shape's sides it may: on the next level up, a corner sub-block's
  # doors sit off the middle of the bigger block's sides (the puzzle's input avoids that).
  def test_matches_brute_force_on_random_schematics
    random = Random.new(2026)
    outcomes = Hash.new(0)
    150.times do
      input = random_schematic(random, doors_anywhere: random.rand < 0.4)
      (0..1).each do |expansions|
        assert_part 1, brute_force(input, expansions), input, expansions
        outcomes[:solved] += 1
      rescue AdventOfCode::Unsupported
        outcomes[:refused] += 1
      end
    end

    assert_operator outcomes[:solved], :>, 30
    assert_operator outcomes[:refused], :>, 10
  end

  private

  # Room T with the given 5x5 shape in the middle of a 5x5 template whose border holds only walls
  # (a) except for corridors (b) to the middle doors, so that only T's shape decides.
  def framed(shape)
    template = %w[aabaa aabaa bbTbb aabaa aabaa]
    corridor = %w[##.## ##.## ..... ##.## ##.##]
    schematic("T" => [template, shape], "a" => [%w[aaaaa] * 5, %w[#####] * 5], "b" => [%w[aaaaa] * 5, corridor])
  end

  # { name => [template lines, shape lines] } as puzzle input.
  def schematic(rooms)
    rooms.map { |name, (template, shape)| "Room \"#{name}\":\n\n#{template.join("\n")}\n\n#{shape.join("\n")}\n" }
         .join("\n")
  end

  # 1 to 4 rooms (one of them T), templates and shapes 3x3 or 5x5. A shape has one door in the
  # middle of each side like the puzzle's (sometimes walled up), or openings anywhere on its
  # border.
  def random_schematic(random, doors_anywhere:)
    names = %w[T a b c].first(random.rand(1..4))
    size = [3, 5].sample(random:)
    rooms = names.to_h do |name|
      template = Array.new(size) { Array.new(size) { names.sample(random:) }.join }
      [name, [template, random_shape(random, size, doors_anywhere)]]
    end
    schematic(rooms)
  end

  def random_shape(random, size, doors_anywhere)
    walls = random.rand(0.2..0.5)
    Array.new(size) do |row|
      Array.new(size) do |col|
        border = [row, col].include?(0) || [row, col].include?(size - 1)
        open = border ? random_opening?(random, size, row, col, doors_anywhere) : random.rand >= walls
        open ? "." : "#"
      end.join
    end
  end

  # Openings anywhere: 30 % of border cells. Puzzle-like: the middle of each side, 85 % of them.
  def random_opening?(random, size, row, col, doors_anywhere)
    return random.rand < 0.3 if doors_anywhere

    [row, col].include?(size / 2) && random.rand < 0.85
  end

  # The reference: draw the whole map and walk it breadth-first from every floor cell of the
  # left column. Only for a few expansions (the map grows by the template size per expansion).
  def brute_force(input, expansions)
    rooms = solution.parse(input)
    names = rooms.fetch("T").template
    expansions.times { names = expand(names) { |name| rooms.fetch(name).template } }
    map = expand(names) { |name| rooms.fetch(name).shape }
    walk(map)
  end

  # Every character of `grid` replaced by the grid the block gives for it.
  def expand(grid, &block_for)
    grid.flat_map do |line|
      blocks = line.chars.map(&block_for)
      blocks.first.each_index.map { |row| blocks.map { |block| block[row] }.join }
    end
  end

  # Breadth-first, one ring of cells per step.
  def walk(map)
    last = map.size - 1
    frontier = (0..last).filter_map { |row| [row, 0] if map[row][0] == "." }
    seen = frontier.to_h { [it, true] }
    steps = 0
    until frontier.empty?
      return steps if frontier.any? { |_, col| col == last }

      frontier = frontier.flat_map { |row, col| unseen_floor(map, seen, row, col) }
      steps += 1
    end
    nil
  end

  # The floor neighbours of (row, col) not seen before, marked as seen.
  def unseen_floor(map, seen, row, col)
    [[row - 1, col], [row + 1, col], [row, col - 1], [row, col + 1]].select do |cell|
      next false if seen[cell] || !cell.all? { it.between?(0, map.size - 1) }

      seen[cell] = map[cell[0]][cell[1]] == "."
    end
  end
end
