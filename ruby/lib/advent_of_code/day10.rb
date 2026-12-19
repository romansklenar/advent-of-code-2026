# frozen_string_literal: true

require_relative "unsupported"

module AdventOfCode
  # Day 10: Icy Expanse. Each region of the input is a maze of walls (`#`), floor (`.`),
  # robots (`@`) and shelters (`S`); walls split it into rooms, at most one robot per room
  # (an assumption about the input, shared by every port: `Unsupported` otherwise, in both parts).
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

    # The best variant of part two (docs/day10.md, "Best variant"); part one's best is the reference.
    def part_two_best(input) = product(input) { |rooms| BroadcastBest.new(rooms).fewest_moves if sheltered?(rooms) }

    # The first straightforward versions: a breadth-first search from every robot to the nearest
    # shelter, and for part two an A* search over the robots' joint positions kept as Arrays
    # (see `BroadcastNaive`).
    def part_one_naive(input) = product(input) { |rooms| total(rooms.map { |room| shelter_distance_naive(room) }) }
    def part_two_naive(input) = product(input) { |rooms| BroadcastNaive.new(rooms).fewest_moves if sheltered?(rooms) }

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
          # An input assumption (it holds for our input): with two robots in one room, part one
          # would be an assignment problem and part two would have to let robots block each other.
          raise Unsupported, "two robots share a room" if tiles[neighbour] == ROBOT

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
    # without an Array per joint position: the shared reference (docs/algorithms.md). A joint
    # position is one Integer, a mixed-radix number whose digit i is robot i's tile (so the start
    # is 0); the fewest known moves to each are kept in a Hash. The estimate is the larger of the
    # farthest robot's distance and the hardest pair of robots: the exact fewest broadcasts that
    # shelter two robots together, looked up in a table for every pair of small rooms (see
    # `Pair`). Each bucket of the queue is a stack (last in, first out).
    class Broadcast
      PAIRED = 1 << 12 # a pair table for two rooms whose sizes multiply to at most this

      def initialize(rooms)
        @rooms = rooms
        @sizes = rooms.map { |room| room.distances.size }
        @places = @sizes.each_with_object([1]) { |size, places| places << (places.last * size) } # digit values
        @places.pop # the product of all sizes: no digit
        @fewest = {}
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
        @queue.each_with_index do |bucket, bound| # `@queue` grows while we walk it
          while (position = bucket&.pop) # a broadcast may push onto this very bucket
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

    # The best variant's search, the port's fastest (`Broadcast` from before the shared
    # reference, about 10 % faster; docs/day10.md, "Best variant"): the fewest known moves in a
    # flat Array indexed by the joint position when there are few enough positions, pair tables
    # only up to a size product of 1024, and each bucket of the queue walked in order.
    class BroadcastBest < Broadcast
      DENSE = 1 << 22 # at most this many joint positions: a flat Array (1.2x faster than a Hash)
      PAIRED = 1 << 10 # a pair table for two rooms whose sizes multiply to at most this

      def initialize(rooms)
        super
        positions = @sizes.inject(1) { |product, size| product * size }
        @fewest = Array.new(positions) if positions <= DENSE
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

      # `Broadcast#pair_tables` with this class's PAIRED (a constant resolves where it is written).
      def pair_tables
        @pairs = @rooms.each_index.to_a.combination(2).select { |a, b| @sizes[a] * @sizes[b] <= PAIRED }
        @tables = @pairs.map { |a, b| Pair.new(@rooms[a], @rooms[b]).fewest_moves }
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
