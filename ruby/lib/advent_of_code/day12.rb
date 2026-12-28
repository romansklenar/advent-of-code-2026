# frozen_string_literal: true

require_relative "unsupported"

module AdventOfCode
  # Day 12: Unfathomable Workshop. Every room type has a template (a square grid of room names)
  # and a shape (a square grid of walls and floor). The workshop is room "T"'s template expanded
  # eight times (every name replaced by that room's template), then every name drawn as its
  # shape. Part one: the fewest steps from the left edge of that map to its right edge. The map
  # is far too big to build. Notes and measurements: docs/day12.md.
  #
  # A block of level 0 is one cell of a shape, a block of level 1 a shape, a block of level L a
  # template filled with blocks of level L - 1. Every block has a door in the middle of each
  # side, and from outside it is only the steps between those four doors: a 4 x 4 matrix,
  # computed from the matrices one level down. That holds while no other opening on a block's
  # border connects to a second one; every block built is checked, and an input that breaks it
  # is Unsupported (the shared reference, from the Go and Rattle ports; ../docs/algorithms.md).
  module Day12
    START = "T"
    EXPANSIONS = 8
    # Sides of a block, in the order of the door matrices. Opposite sides add up to 3.
    TOP = 0
    LEFT = 1
    RIGHT = 2
    BOTTOM = 3
    HEADER = /\ARoom "(.)":\z/
    # [rows, columns] to the neighbouring sub-block across each side.
    STEP = [[-1, 0], [0, -1], [0, 1], [1, 0]].freeze

    # Level 0: a floor cell's four doors are the cell itself, 0 steps apart; a wall's are
    # unreachable (nil) from each other.
    CELLS = { "." => Array.new(4) { Array.new(4, 0) }, "#" => Array.new(4) { Array.new(4) } }.freeze

    Room = Struct.new(:template, :shape)

    module_function

    # Door matrices bottom up, only for the rooms that room T's map really contains at each level;
    # the map itself is room T at the top level. nil when no path crosses it.
    def part_one(input, expansions = EXPANSIONS)
      rooms = parse(input)
      top = expansions + 2
      matrices = {}
      needed(rooms, top).each_with_index do |names, level|
        next if level.zero? # cells, not rooms

        matrices = doors(rooms, names, level, matrices)
      end
      matrices.fetch(START)[LEFT][RIGHT]
    end

    # The door matrices of the rooms `names` at `level`, from those of the level below.
    def doors(rooms, names, level, below)
      names.to_h do |name|
        room = rooms[name]
        plan = level == 1 ? room.shape.map { |row| row.chars.map { CELLS[it] } } : blocks(room.template, below)
        [name, Block.new(plan).doors]
      end
    end

    # The door matrices of the rooms a template names, as a grid.
    def blocks(template, doors) = template.map { |row| row.chars.map { doors.fetch(it) } }

    # For every level 0..top, the names of the rooms that occur as a block of that level in room
    # T's map (level 0, the cells, has none).
    def needed(rooms, top)
      levels = [[START]]
      (top - 1).times { levels.unshift(levels.first.flat_map { rooms[it].template.join.chars }.uniq) }
      levels.unshift([])
    end

    # Rooms by name. Paragraphs come in threes: `Room "X":`, its template, its shape.
    def parse(input)
      paragraphs = input.delete("\r").strip.split(/\n\s*\n/)
      rooms = paragraphs.each_slice(3).to_h do |header, template, shape|
        name = header[HEADER, 1] or raise ArgumentError, "expected Room \"X\":, got #{header.inspect}"
        [name, Room.new(template.to_s.split, shape.to_s.split)]
      end
      raise ArgumentError, "every room needs one header, template and shape" if paragraphs.size != 3 * rooms.size
      raise ArgumentError, "no room #{START}" unless rooms.key?(START)

      validate(rooms)
      rooms
    end

    # Every template and shape is n x n for one odd n, so that every side has a middle.
    def validate(rooms)
      grids = rooms.values.flat_map(&:to_a) # templates and shapes
      raise ArgumentError, "every grid must be n x n, with the same odd n" unless odd_squares?(grids)
      raise ArgumentError, "a shape holds only # and ." unless rooms.values.map(&:shape).join.delete("#.").empty?

      names = rooms.values.map(&:template).join.chars.uniq
      raise ArgumentError, "a template names an unknown room" unless names.all? { rooms.key?(it) }
    end

    def odd_squares?(grids)
      size = grids.first.size
      size.odd? && grids.all? { |grid| grid.size == size && grid.all? { |line| line.size == size } }
    end

    # A block made of an n x n grid of sub-blocks (`plan`, their door matrices). Its graph has a
    # node for every door of every sub-block: node `cell * 4 + side`, cells numbered row by row.
    # Inside a sub-block its matrix gives the steps between its doors; the facing doors of two
    # neighbouring sub-blocks are one step apart.
    class Block
      def initialize(plan)
        @size = plan.size
        @cells = plan.flatten(1)
      end

      # The steps between the block's four middle doors (nil: unreachable), from Dijkstra over
      # the graph from three of them: the steps are symmetric, and the diagonal is never read.
      def doors
        raise Unsupported, "a block is passable through a doorway off the middle of a side" if side_door?

        matrix = Array.new(4) { Array.new(4) }
        (TOP...BOTTOM).each do |from|
          steps = shortest_steps(door(from))
          ((from + 1)..BOTTOM).each { |to| matrix[from][to] = matrix[to][from] = steps[door(to)] }
        end
        matrix
      end

      private

      # The node of the door in the middle of `side`.
      def door(side) = border_node(side, @size / 2)

      # The node of the `offset`-th sub-block door along `side` of the block's border.
      def border_node(side, offset)
        cell = case side
               when TOP then offset
               when LEFT then offset * @size
               when RIGHT then (offset * @size) + @size - 1
               else ((@size - 1) * @size) + offset
               end
        (cell * 4) + side
      end

      # The door facing `side` of sub-block `cell` across their shared side, nil on the border.
      def facing(cell, side)
        row = cell / @size
        col = cell % @size
        down, right = STEP[side]
        row += down
        col += right
        ((((row * @size) + col) * 4) + 3 - side) if row >= 0 && row < @size && col >= 0 && col < @size
      end

      # Steps from `source` to every node (nil: unreachable).
      def shortest_steps(source)
        steps = Array.new(@cells.size * 4)
        steps[source] = 0
        queue = Heap.new
        queue.push(0, source)
        until queue.empty?
          distance, node = queue.pop
          next if distance > steps[node] # queued again with fewer steps

          each_edge(node) do |neighbour, weight|
            candidate = distance + weight
            next if steps[neighbour] && steps[neighbour] <= candidate

            steps[neighbour] = candidate
            queue.push(candidate, neighbour)
          end
        end
        steps
      end

      # Yields [neighbour, steps] for every edge from `node`: to the other doors of its sub-block,
      # and across to the facing door of the neighbouring one.
      def each_edge(node)
        cell = node / 4
        side = node % 4
        inside = @cells[cell][side]
        4.times { |other| yield (cell * 4) + other, inside[other] if other != side && inside[other] }
        across = facing(cell, side)
        yield across, 1 if across
      end

      # Whether a door on the block's border other than the four middle ones connects to another
      # border door. If none does, a path never enters or leaves the block anywhere else, so the
      # four middle doors describe it completely.
      def side_door?
        groups = connected_doors
        border = (TOP..BOTTOM).flat_map { |side| (0...@size).map { |offset| [border_node(side, offset), offset] } }
        border.group_by { |node, _| groups.find(node) }.each_value.any? do |doors|
          doors.size > 1 && doors.any? { |_, offset| offset != @size / 2 }
        end
      end

      # The doors in groups that are connected (union-find): inside a sub-block, and across.
      def connected_doors
        groups = UnionFind.new(@cells.size * 4)
        @cells.each_with_index do |matrix, cell|
          4.times do |from|
            4.times do |to|
              groups.union((cell * 4) + from, (cell * 4) + to) if from < to && matrix[from][to]
            end
          end
          [RIGHT, BOTTOM].each { |side| (across = facing(cell, side)) && groups.union((cell * 4) + side, across) }
        end
        groups
      end
    end

    # Disjoint sets of the integers 0...size, for `Block#side_door?`.
    class UnionFind
      def initialize(size)
        @parent = Array.new(size) { it }
      end

      def find(node)
        node = @parent[node] = @parent[@parent[node]] while @parent[node] != node # path halving
        node
      end

      def union(first, second)
        @parent[find(first)] = find(second)
      end
    end

    # A binary min-heap of [distance, node] pairs, smallest distance on top, for Dijkstra
    # (Ruby has no priority queue in its core library, and Spinel no gems).
    class Heap
      def initialize
        @items = []
      end

      def empty? = @items.empty?

      def push(distance, node)
        @items << [distance, node]
        child = @items.size - 1
        while child.positive?
          parent = (child - 1) / 2
          break if @items[parent][0] <= @items[child][0]

          @items[parent], @items[child] = @items[child], @items[parent]
          child = parent
        end
      end

      # The pair with the smallest distance, removed.
      def pop
        top = @items.first
        last = @items.pop
        return top if @items.empty?

        @items[0] = last
        sift_down
        top
      end

      private

      # Moves the top pair down below every smaller child: the nearer of the two children each time.
      def sift_down
        parent = 0
        while (child = (2 * parent) + 1) < @items.size
          child += 1 if child + 1 < @items.size && @items[child + 1][0] < @items[child][0]
          break if @items[parent][0] <= @items[child][0]

          @items[parent], @items[child] = @items[child], @items[parent]
          parent = child
        end
      end
    end
  end
end
