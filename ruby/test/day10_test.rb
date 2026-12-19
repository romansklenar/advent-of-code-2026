# frozen_string_literal: true

require_relative "test_helper"

class Day10Test < AdventOfCode::DayTest
  day 10

  MOVES = [[-1, 0], [1, 0], [0, -1], [0, 1]].freeze

  def test_examples
    assert_part 1, 28 * 36 * 48, example
    assert_part 2, 21 * 16 * 34, example
  end

  def test_every_example_region_on_its_own
    regions = example.split("\n\n")

    [28, 36, 48].zip(regions) { |moves, region| assert_part 1, moves, region }
    [21, 16, 34].zip(regions) { |moves, region| assert_part 2, moves, region }
  end

  def test_one_robot_in_a_corridor
    assert_part 1, 3, map(%w[###### #@..S# ######])
    assert_part 2, 3, map(%w[###### #S..@# ######])
  end

  def test_a_robot_leaves_its_shelter_when_it_can
    # The left robot needs L, the right one R; each move takes the other robot off its shelter.
    region = map(%w[####### #S@#@S# #######])

    assert_part 1, 2, region
    assert_part 2, nil, region
  end

  def test_a_blocked_robot_waits_on_its_shelter
    # The lower robot reaches its shelter with the first move and then stays there, against the wall.
    region = map(%w[####### #@...S# ####### #@S#### #######])

    assert_part 1, 4 + 1, region
    assert_part 2, 4, region
  end

  def test_nearest_of_several_shelters
    region = map(%w[####### #S..@S# #.....# #######])

    assert_part 1, 1, region
    assert_part 2, 1, region
  end

  def test_a_room_without_a_shelter_has_no_answer
    input = [map(%w[##### #@..# #####]), map(%w[#### #@S# ####])].join("\n\n")

    assert_part 1, nil, input
    assert_part 2, nil, input
  end

  def test_a_region_without_robots_needs_no_moves
    input = [map(%w[##### #..S# #####]), map(%w[#### #@S# ####])].join("\n\n")

    assert_part 1, 0, input
    assert_part 2, 0, input
  end

  def test_no_region_has_no_answer
    assert_part 1, nil, ""
    assert_part 2, nil, "\n\n"
  end

  def test_the_map_edge_is_a_wall
    assert_part 1, 3, map(%w[@..S])
    assert_part 2, 3, map(%w[@..S])
  end

  def test_tolerates_crlf_and_extra_blank_lines
    regions = [map(%w[##### #@.S# #####]), map(%w[#### #S@# ####])]
    input = "\r\n#{regions.join("\r\n\r\n \r\n")}\r\n".gsub(/(?<!\r)\n/, "\r\n")

    assert_part 1, 2 * 1, input
    assert_part 2, 2 * 1, input
  end

  def test_rejects_malformed_regions
    [
      map(%w[##### #@.S #####]),              # ragged
      map(%w[##### #@xS# #####])              # unknown tile
    ].each do |region|
      assert_part_raises 1, region
      assert_part_raises 2, region
    end
  end

  # The model of every port: one robot per room. Two robots in one room are unsupported in both
  # parts, even where part one alone could be solved.
  def test_robots_sharing_a_room_are_unsupported
    [
      map(%w[##### #@@S# #####]),
      map(%w[#### #@.# #..# #S@# ####]) # further apart
    ].product([1, 2]).each { |region, part| assert_part_raises part, region, AdventOfCode::Unsupported }
  end

  # Two rooms of 70 tiles: too big together for a pair table (Broadcast::PAIRED), so only the
  # farthest robot's distance guides the search.
  def test_rooms_too_big_for_a_pair_table
    region = "@#{'.' * 68}S\n#{'#' * 70}\n#{'.' * 10}@#{'.' * 58}S"

    assert_operator 70 * 70, :>, solution::Broadcast::PAIRED
    assert_part 2, 69, region
  end

  # 6 rooms of 13 tiles: 13**6 joint positions. Every robot only needs to walk right, so the
  # farthest one decides.
  def test_many_rooms
    starts = [0, 3, 5, 1, 8, 2]
    region = starts.map { |start| "#{'.' * start}@#{'.' * (11 - start)}S" }.join("\n#{'#' * 13}\n")

    assert_part 1, starts.sum { |start| 12 - start }, region
    assert_part 2, 12, region
  end

  def test_matches_a_plain_search_on_random_regions
    random = Random.new(10)
    150.times do
      region = random_region(random)

      assert_part 1, oracle_one(region), region
      assert_part 2, oracle_two(region), region
    end
  end

  def test_versions_agree_on_random_inputs
    random = Random.new(2026)
    50.times do
      assert_versions_agree Array.new(random.rand(1..3)) { random_region(random) }.join("\n\n")
    end
  end

  private

  # Up to four rooms side by side, each a box of random floor and walls with one robot anywhere
  # and mostly one or two shelters; the floor of a room need not be connected.
  def random_region(random)
    height = random.rand(1..3)
    rooms = Array.new(random.rand(1..4)) { random_room(random, height, random.rand(1..4)) }
    rows = Array.new(height) { |y| rooms.map { |room| room[y] }.join("#") }
    rows.map { |row| "##{row}#" }.then { |inner| [border(inner), *inner, border(inner)] }.join("\n")
  end

  def random_room(random, height, width)
    tiles = Array.new(height * width) { random.rand < 0.2 ? "#" : "." }
    spots = (0...tiles.size).to_a.shuffle(random: random)
    tiles[spots.pop] = "@"
    shelters = random.rand < 0.1 ? 0 : random.rand(1..2)
    shelters.times { tiles[spots.pop] = "S" unless spots.empty? }
    tiles.each_slice(width).map(&:join)
  end

  def border(rows) = "#" * rows.first.size

  # Rows as `%w[...]`: in a double-quoted string "#@S" would interpolate @S.
  def map(rows) = rows.join("\n")

  def grid(region) = region.split("\n")

  # The tile at a grid position, nil outside the grid.
  def tile_at(rows, (row, column))
    rows[row][column] if row.between?(0, rows.size - 1) && column.between?(0, rows[row].size - 1)
  end

  def open?(rows, tile) = !["#", nil].include?(tile_at(rows, tile))

  def step((row, column), (down, right)) = [row + down, column + right]

  def robots(rows)
    rows.each_with_index.flat_map { |row, y| (0...row.size).select { |x| row[x] == "@" }.map { |x| [y, x] } }
  end

  # Part one without rooms: a breadth-first search over the grid from every robot.
  def oracle_one(region)
    rows = grid(region)
    distances = robots(rows).map { |robot| shelter_distance(rows, robot) }
    distances.sum unless distances.include?(nil)
  end

  def shelter_distance(rows, start)
    distances = { start => 0 }
    queue = [start]
    queue.each do |tile|
      return distances[tile] if tile_at(rows, tile) == "S"

      MOVES.map { |move| step(tile, move) }.each do |neighbour|
        next if !open?(rows, neighbour) || distances.key?(neighbour)

        distances[neighbour] = distances[tile] + 1
        queue << neighbour
      end
    end
    nil
  end

  # Part two without rooms or estimates: a breadth-first search, layer by layer, over the robots'
  # joint grid positions.
  def oracle_two(region)
    rows = grid(region)
    layer = [robots(rows)]
    seen = { layer.first => true }
    moves = 0
    until layer.empty? # nil once no new joint position is left: the robots never meet the goal
      return moves if layer.any? { |robots| sheltered?(rows, robots) }

      layer = layer.flat_map { |robots| broadcasts(rows, robots) }.uniq.reject { |robots| seen.key?(robots) }
      layer.each { |robots| seen[robots] = true }
      moves += 1
    end
  end

  def sheltered?(rows, robots) = robots.all? { |tile| tile_at(rows, tile) == "S" }

  def broadcasts(rows, robots)
    MOVES.map { |move| robots.map { |tile| open?(rows, step(tile, move)) ? step(tile, move) : tile } }
  end
end
