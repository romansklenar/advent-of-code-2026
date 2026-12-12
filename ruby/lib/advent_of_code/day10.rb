# frozen_string_literal: true

module AdventOfCode
  # Day 10: Icy Expanse. Each region of the input is a maze of walls (`#`), floor (`.`),
  # robots (`@`) and shelters (`S`); walls split it into rooms, at most one robot per room.
  # Part one moves the robots one at a time, so a region needs the sum of every robot's
  # distance to its nearest shelter. Part two broadcasts every move to all robots of the region
  # at once (a robot facing a wall stays put) until all of them stand on a shelter together.
  # Both answers are the product over the regions. Notes and measurements: docs/day10.md.
  module Day10
    # A robot's room, its tiles numbered 0, 1, 2, ... in breadth-first order from the robot, so
    # the robot stands on 0. `moves[direction][tile]` is the tile a move leads to (the same tile
    # when a wall is in the way), `distances[tile]` the distance to the nearest of the
    # `shelters` (nil when the room has none).
    Room = Struct.new(:moves, :distances, :shelters)

    # Tiles as bytes: comparing Integers allocates nothing, while `string[index]` makes a String.
    WALL = "#".ord
    ROBOT = "@".ord
    SHELTER = "S".ord
    ROW = /\A[#.@S]+\z/

    module_function

    def part_one(input) = product(input) { |rooms| rooms.sum { |room| room.distances[0] } if sheltered?(rooms) }
    def part_two(input) = product(input) { |rooms| Broadcast.new(rooms).fewest_moves if sheltered?(rooms) }

    # The first straightforward versions: a breadth-first search from every robot to the nearest
    # shelter, and for part two an A* search over the robots' joint positions kept as Arrays
    # (see `BroadcastNaive`).
    def part_one_naive(input) = product(input) { |rooms| total(rooms.map { |room| shelter_distance_naive(room) }) }
    def part_two_naive(input) = product(input) { |rooms| BroadcastNaive.new(rooms).fewest_moves if sheltered?(rooms) }

    # Speed-first twin of part_two (see `BroadcastFast`).
    def part_two_fast(input) = product(input) { |rooms| BroadcastFast.new(rooms).fewest_moves if sheltered?(rooms) }

    # The fewest moves of every region (the block computes them from its rooms) multiplied
    # together; nil when a region has no answer or there is no region at all.
    def product(input)
      regions = input.delete("\r").split(/\n[ \t]*\n/).map(&:split).reject(&:empty?)
      answers = regions.map { |rows| yield rooms(rows) }
      answers.reduce { |product, moves| product * moves } unless answers.include?(nil)
    end

    def sheltered?(rooms) = rooms.all? { |room| room.distances[0] }

    # The rooms of a region that hold a robot. Tiles are indexed in the rows joined into one
    # list of bytes, framed by walls so that every tile has four neighbours.
    def rooms(rows)
      width = rows.first.size + 2
      unless rows.all? { |row| row.size == width - 2 && ROW.match?(row) }
        raise ArgumentError, "a region must be a rectangle of #.@S"
      end

      tiles = ["#" * width, *rows.map { |row| "##{row}#" }, "#" * width].join.bytes
      offsets = [-width, width, -1, 1] # up, down, left, right
      (0...tiles.size).select { |tile| tiles[tile] == ROBOT }.map { |robot| room(tiles, robot, offsets) }
    end

    def room(tiles, robot, offsets)
      order = flood(tiles, robot, offsets)
      number = Array.new(tiles.size) # tile => its number in the room
      order.each_with_index { |tile, index| number[tile] = index }
      moves = offsets.map { |offset| order.map { |tile| number[tile + offset] || number[tile] } }
      shelters = order.each_index.select { |index| tiles[order[index]] == SHELTER }
      Room.new(moves, breadth_first(moves, shelters), shelters)
    end

    # The tiles of the robot's room in breadth-first order from the robot.
    def flood(tiles, robot, offsets)
      order = [robot]
      seen = Array.new(tiles.size)
      seen[robot] = true
      order.each do |tile| # `order` grows while we walk it
        offsets.each do |offset|
          neighbour = tile + offset
          next if tiles[neighbour] == WALL || seen[neighbour]
          raise ArgumentError, "two robots share a room" if tiles[neighbour] == ROBOT

          seen[neighbour] = true
          order << neighbour
        end
      end
      order
    end

    # Distances from the nearest of `sources` to every tile (nil where unreachable). Moves go
    # both ways between floor tiles, so distances from the shelters are distances to them.
    def breadth_first(moves, sources)
      distances = Array.new(moves.first.size)
      sources.each { |tile| distances[tile] = 0 }
      queue = sources.dup
      queue.each do |tile| # `queue` grows while we walk it
        moves.each do |move|
          next if distances[to = move[tile]]

          distances[to] = distances[tile] + 1
          queue << to
        end
      end
      distances
    end

    def shelter_distance_naive(room) = breadth_first(room.moves, [0]).values_at(*room.shelters).min

    def total(distances)
      distances.sum unless distances.include?(nil)
    end

    # A* with the estimate "the farthest robot still needs this many moves": a broadcast brings
    # every robot at most one step closer, so the estimate never overshoots, and it changes by at
    # most one per move, so the first position taken from the queue with all robots sheltered is
    # reached in the fewest moves. The queue is an Array of buckets indexed by moves made +
    # estimate; a position reached again with fewer moves is queued again. A joint position is an
    # Array with every robot's tile.
    class BroadcastNaive
      def initialize(rooms)
        @rooms = rooms
        @fewest = {} # joint position => fewest moves known to reach it
        @queue = []
      end

      def fewest_moves
        start = Array.new(@rooms.size, 0)
        @fewest[start] = 0
        @queue[farthest(start)] = [start]
        @queue.each_with_index do |bucket, bound| # `@queue` and its buckets grow while we walk them
          bucket&.each do |tiles|
            made = @fewest[tiles]
            next if made + farthest(tiles) > bound # queued again with fewer moves
            return made if made == bound # nobody has to move any more

            4.times { |direction| broadcast(tiles, direction, made + 1) }
          end
        end
        nil
      end

      private

      def broadcast(tiles, direction, made)
        moved = tiles.each_with_index.map { |tile, robot| @rooms[robot].moves[direction][tile] }
        return if @fewest.key?(moved) && @fewest[moved] <= made

        @fewest[moved] = made
        (@queue[made + farthest(moved)] ||= []) << moved
      end

      def farthest(tiles) = tiles.each_with_index.map { |tile, robot| @rooms[robot].distances[tile] }.max || 0
    end

    # Part two's A* search (the one of `BroadcastNaive`) with a sharper estimate and
    # without an Array per joint position. A joint position is one Integer, a mixed-radix number
    # whose digit i is robot i's tile (so the start is 0); the fewest known moves to each are kept
    # in a flat Array indexed by the position when there are few enough positions, else in a Hash.
    # The estimate is the larger of the farthest robot's distance and the hardest pair of robots:
    # the exact fewest broadcasts that shelter two robots together, looked up in a table for every
    # pair of small rooms (see `Pair`).
    class Broadcast
      DENSE = 1 << 22
      PAIRED = 1 << 10

      def initialize(rooms)
        @rooms = rooms
        @sizes = rooms.map { |room| room.distances.size }
        @places = @sizes.each_with_object([1]) { |size, places| places << (places.last * size) }
        positions = @places.pop
        @fewest = positions <= DENSE ? Array.new(positions) : {}
        pair_tables
        @robots = rooms.size
        @tiles = Array.new(@robots) # the position being expanded, one tile per robot
        @moved = Array.new(@robots) # where a broadcast takes it
        @queue = []
      end

      def fewest_moves
        unpack(0)
        remaining = estimate(@tiles) or return # two robots never stand on shelters together
        @fewest[0] = 0
        @queue[remaining] = [0]
        @queue.each_with_index do |bucket, bound| # `@queue` and its buckets grow while we walk them
          bucket&.each do |position|
            made = visit(position, bound)
            return made if made
          end
        end
        nil
      end

      private

      def pair_tables
        @pairs = @rooms.each_index.to_a.combination(2).select { |a, b| @sizes[a] * @sizes[b] <= PAIRED }
        @tables = @pairs.map { |a, b| Pair.new(@rooms[a], @rooms[b]).fewest_moves }
      end

      # Unpacks `position` into `@tiles` and broadcasts all four moves from it, unless it was
      # queued again with fewer moves. Returns the moves made when every robot is sheltered.
      def visit(position, bound)
        made = @fewest[position]
        unpack(position)
        remaining = estimate(@tiles)
        return if made + remaining != bound
        return made if remaining.zero?

        4.times { |direction| broadcast(direction, made + 1) }
        nil
      end

      # The loops over robots are `Integer#times`: written in Ruby, so YJIT compiles it together
      # with the block, 2.7x faster here than `each_with_index`, which calls the block from C.
      def broadcast(direction, made)
        position = 0
        @robots.times do |robot|
          tile = @moved[robot] = @rooms[robot].moves[direction][@tiles[robot]]
          position += tile * @places[robot]
        end
        known = @fewest[position]
        return if known && known <= made

        remaining = estimate(@moved) or return # a dead end: two robots can no longer meet their goal
        @fewest[position] = made
        (@queue[made + remaining] ||= []) << position
      end

      def unpack(position)
        @robots.times do |robot|
          @tiles[robot] = position % @sizes[robot]
          position /= @sizes[robot]
        end
      end

      # The farthest robot's distance or the hardest pair's broadcasts, whichever is larger; nil
      # when a pair can never be sheltered together from here.
      def estimate(tiles)
        remaining = 0
        @robots.times do |robot|
          distance = @rooms[robot].distances[tiles[robot]]
          remaining = distance if distance > remaining
        end
        @pairs.size.times do |pair|
          a, b = @pairs[pair]
          moves = @tables[pair][(tiles[a] * @sizes[b]) + tiles[b]] or return nil
          remaining = moves if moves > remaining
        end
        remaining
      end
    end

    # Speed-first twin of `Broadcast` (part_two_fast, ~11 % faster, see docs/day10.md): the same
    # search, but the loops over robots and pairs are `while` loops over tables kept per robot.
    class BroadcastFast < Broadcast
      def initialize(rooms)
        super
        @moves = rooms.map(&:moves)
        @distances = rooms.map(&:distances)
      end

      private

      def broadcast(direction, made)
        position = 0
        robot = 0
        while robot < @robots
          tile = @moved[robot] = @moves[robot][direction][@tiles[robot]]
          position += tile * @places[robot]
          robot += 1
        end
        known = @fewest[position]
        return if known && known <= made

        remaining = estimate(@moved) or return
        @fewest[position] = made
        (@queue[made + remaining] ||= []) << position
      end

      def unpack(position)
        robot = 0
        while robot < @robots
          size = @sizes[robot]
          @tiles[robot] = position % size
          position /= size
          robot += 1
        end
      end

      def estimate(tiles)
        remaining = 0
        robot = 0
        while robot < @robots
          distance = @distances[robot][tiles[robot]]
          remaining = distance if distance > remaining
          robot += 1
        end
        pair = 0
        while pair < @pairs.size
          a, b = @pairs[pair]
          moves = @tables[pair][(tiles[a] * @sizes[b]) + tiles[b]] or return nil
          remaining = moves if moves > remaining
          pair += 1
        end
        remaining
      end
    end

    # Two robots alone: the fewest broadcasts that shelter both, from every pair of their tiles,
    # indexed by tile of a * size of b + tile of b (nil where they never stand on shelters
    # together). A breadth-first search backwards from every pair of shelters.
    class Pair
      def initialize(first, second)
        @first = first
        @size = second.distances.size
        @shelters = first.shelters.product(second.shelters).map { |tile, other| (tile * @size) + other }
        @sources = [sources(first), sources(second)]
      end

      def fewest_moves
        fewest = Array.new(@first.distances.size * @size)
        @shelters.each { |pair| fewest[pair] = 0 }
        queue = @shelters.dup
        queue.each do |pair| # `queue` grows while we walk it
          each_source(pair) do |from|
            next if fewest[from]

            fewest[from] = fewest[pair] + 1
            queue << from
          end
        end
        fewest
      end

      private

      # Yields every pair of tiles from which one broadcast leads to `pair`.
      def each_source(pair)
        tile, other = pair.divmod(@size)
        first, second = @sources
        4.times do |direction|
          first[direction][tile].each do |from|
            second[direction][other].each { |from_other| yield (from * @size) + from_other }
          end
        end
      end

      # `sources(room)[direction][tile]`: the tiles from which a move in `direction` ends on `tile`.
      def sources(room)
        room.moves.map do |move|
          inverse = Array.new(move.size) { [] }
          move.each_with_index { |to, from| inverse[to] << from }
          inverse
        end
      end
    end
  end
end
