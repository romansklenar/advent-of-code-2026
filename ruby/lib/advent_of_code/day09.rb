# frozen_string_literal: true

module AdventOfCode
  # Day 9: Peaceful Parlor. A grid of obstructions (#), damaged tiles (.) and traces, each of
  # which links exactly two of its four neighbours. Part one deduces every damaged trace that
  # local reasoning pins down and sums the print times of the known traces; part two repairs
  # the whole board so that the traces form one closed loop through every free tile.
  # Notes and measurements: docs/day09.md.
  module Day09
    NORTH = 1
    EAST = 2
    SOUTH = 4
    WEST = 8
    DIRECTIONS = [NORTH, EAST, SOUTH, WEST].freeze
    OPPOSITE = { NORTH => SOUTH, EAST => WEST, SOUTH => NORTH, WEST => EAST }.freeze
    OFFSET = { NORTH => [-1, 0], EAST => [0, 1], SOUTH => [1, 0], WEST => [0, -1] }.freeze

    # A trace is the set of directions it links, as a bit mask.
    SHAPES = { "|" => NORTH | SOUTH, "-" => EAST | WEST, "F" => SOUTH | EAST,
               "7" => SOUTH | WEST, "L" => NORTH | EAST, "J" => NORTH | WEST }.freeze
    BASE_PRINT_TIME = { "|" => 2, "-" => 3, "F" => 5, "7" => 7, "L" => 11, "J" => 13 }.freeze
    TILE = /\A[#.|\-F7LJ]+\z/

    # Raised when the known traces cannot all be part of a valid board.
    class Contradiction < StandardError; end

    module_function

    def part_one(input) = unless_contradiction { Board.new(input).deduce.print_time }
    def part_two(input) = unless_contradiction { only_loop(Circuit.new(input)) }

    # The straightforward version of part one, an independent cross-check: every tile keeps a
    # list of the shapes it could still be; sweep the grid dropping shapes no neighbour agrees
    # with, until stable.
    def part_one_naive(input)
      unless_contradiction do
        grid = rows(input).map { |row| row.chars.map { |tile| tile == "." ? SHAPES.keys : [tile] } }
        nil while narrow!(grid)
        known_print_time(grid)
      end
    end

    # The straightforward version of part two: the same rules, deduced by whole-grid sweeps.
    def part_two_naive(input) = unless_contradiction { only_loop(SweepingCircuit.new(input)) }

    # The print time of the one loop the circuit can be repaired into; nil when there is none
    # (also on a board without free tiles), or more than one (the shared reference counts up to
    # two, ../docs/algorithms.md).
    def only_loop(circuit)
      return unless circuit.free_tiles?

      loops = circuit.repairs(2)
      loops.first.print_time if loops.one?
    end

    # A board that contradicts itself has no answer: nil.
    def unless_contradiction
      yield
    rescue Contradiction
      nil
    end

    def rows(input)
      rows = input.lines(chomp: true).reject(&:empty?)
      raise ArgumentError, "empty board" if rows.empty?
      raise ArgumentError, "rows differ in length" unless rows.map(&:size).uniq.one?
      raise ArgumentError, "unknown tile" unless rows.all?(TILE)

      rows
    end

    # Obstructions and unknown tiles (nil) print in no time.
    def print_time(tile, row, column) = BASE_PRINT_TIME.fetch(tile, 0) * (1 + row + (1000 * column))

    def known_print_time(grid)
      grid.each_with_index.sum do |row, y|
        row.each_with_index.sum { |shapes, x| shapes.one? ? print_time(shapes.first, y, x) : 0 }
      end
    end

    # One sweep of the naive part one; true when it dropped a shape anywhere.
    def narrow!(grid)
      changed = false
      grid.each_with_index do |row, y|
        row.each_with_index do |shapes, x|
          kept = shapes.select { |tile| DIRECTIONS.all? { |dir| agreed?(grid, y, x, tile, dir) } }
          raise Contradiction if kept.empty?

          changed ||= kept.size < shapes.size
          row[x] = kept
        end
      end
      changed
    end

    # Whether some shape the neighbour in `dir` may still have agrees on the link between us.
    # Outside the grid counts as an obstruction.
    def agreed?(grid, row, column, tile, dir)
      linked = SHAPES.fetch(tile, 0).anybits?(dir)
      row_step, column_step = OFFSET[dir]
      row += row_step
      column += column_step
      inside = row.between?(0, grid.size - 1) && column.between?(0, grid[row].size - 1)
      neighbours = inside ? grid[row][column] : ["#"]
      neighbours.any? { |other| SHAPES.fetch(other, 0).anybits?(OPPOSITE[dir]) == linked }
    end

    # The board as links between neighbouring free tiles. A link is either decided (linked or
    # cut) or still open; every free tile needs exactly two links. Tiles are numbered row by row
    # in a grid framed by obstructions, so a neighbour is one addition away.
    class Board
      LINK_COUNT = Array.new(16) { |mask| mask.digits(2).sum }.freeze
      TRACE = SHAPES.invert.freeze

      def initialize(input)
        rows = Day09.rows(input)
        @width = rows.first.size + 2
        frame = "#" * @width
        @tiles = [frame, *rows.map { |row| "##{row}#" }, frame].join.chars
        @step = { NORTH => -@width, EAST => 1, SOUTH => @width, WEST => -1 }
        @direction = @step.invert
        find_open_links
        @linked = Array.new(@tiles.size, 0) # directions linked, per tile
        @links = 0
        @queue = []
        lay_known_traces
        @queue = @free.dup # tiles to settle: all of them, once the known traces are laid
      end

      def initialize_copy(_board)
        super
        @linked = @linked.dup
        @open = @open.dup
        @queue = @queue.dup
      end

      # Applies the two rules of a free tile until nothing changes: two links cut the rest,
      # and when exactly two are possible, they are links.
      def deduce
        while (tile = @queue.pop)
          settle(tile)
        end
        self
      end

      def free_tiles? = !@free.empty?

      def print_time
        @free.sum do |tile|
          row = (tile / @width) - 1 # minus the frame; `/` and `%` allocate no pair like `divmod`
          column = (tile % @width) - 1
          Day09.print_time(TRACE[@linked[tile]], row, column)
        end
      end

      # The board as rows of tiles; a tile without two links yet shows as ".".
      def to_s
        tiles = @tiles.each_index.map { |tile| @tiles[tile] == "#" ? "#" : TRACE.fetch(@linked[tile], ".") }
        tiles.each_slice(@width).to_a[1..-2].map { |row| row[1..-2].join }.join("\n")
      end

      def link(tile, dir)
        return self if @linked[tile].anybits?(dir)
        raise Contradiction unless @open[tile].anybits?(dir)

        neighbour = tile + @step[dir]
        @linked[tile] |= dir
        @linked[neighbour] |= OPPOSITE[dir]
        @links += 1
        decide(tile, dir, neighbour)
        joined(tile, neighbour)
        self
      end

      def cut(tile, dir)
        decide(tile, dir, tile + @step[dir]) if @open[tile].anybits?(dir)
      end

      private

      # Every free tile starts with a possible link towards each free neighbour. One pass per
      # direction over a Boolean array: faster than summing four checks per tile (docs/day09.md).
      def find_open_links
        obstructed = @tiles.map { |tile| tile == "#" }
        @free = @tiles.each_index.reject { |tile| obstructed[tile] }
        @open = Array.new(@tiles.size, 0) # directions still undecided, per tile
        @step.each { |dir, step| @free.each { |tile| @open[tile] |= dir unless obstructed[tile + step] } }
      end

      def lay_known_traces
        @free.each do |tile|
          links = SHAPES[@tiles[tile]] or next
          DIRECTIONS.each { |dir| links.anybits?(dir) ? link(tile, dir) : cut(tile, dir) }
        end
      end

      def settle(tile)
        open = @open[tile]
        linked = LINK_COUNT[@linked[tile]]
        possible = linked + LINK_COUNT[open]
        raise Contradiction if linked > 2 || possible < 2
        return if open.zero? # already settled: most pops, since each decision queues two tiles

        if linked == 2
          each_direction(open) { |dir| cut(tile, dir) }
        elsif possible == 2
          each_direction(open) { |dir| link(tile, dir) }
        end
      end

      def each_direction(mask)
        DIRECTIONS.each { |dir| yield dir if mask.anybits?(dir) }
      end

      def decide(tile, dir, neighbour)
        @open[tile] &= ~dir
        @open[neighbour] &= ~OPPOSITE[dir]
        @queue << tile << neighbour
      end

      # Called after every new link; part one needs nothing more.
      def joined(_tile, _neighbour) = nil
    end

    # Part two's board: the traces must form one closed loop through every free tile. Adds the
    # loop rule to the local ones, and guesses (with backtracking) when the rules run out.
    class Circuit < Board
      def initialize(input)
        @ends = [] # other end of the path ending at a tile; a lone tile is its own end
        super
      end

      def initialize_copy(_circuit)
        super
        @ends = @ends.dup
      end

      # Up to `wanted` complete boards (one loop through every free tile) this one can become.
      # Deduces; when the rules run out, takes the first open link and tries both ways: as a link
      # on a copy, then cut here, where deduction goes on. A contradiction ends that branch.
      #
      # Known limit: nothing bounds the search, and every guess copies the board and recurses. An
      # unfavourable board (not the real input) may not finish: an empty 9 × 9 one was stopped after
      # 20 s; an empty 100 × 100 one raises SystemStackError. Measurements and a remedy: docs/day09.md.
      def repairs(wanted)
        found = []
        loop do
          deduce
          return found << self if @links == @free.size

          tile = @open.index(&:positive?)
          dir = DIRECTIONS.find { |direction| @open[tile].anybits?(direction) }
          found.concat(linked_repairs(tile, dir, wanted - found.size))
          return found if found.size == wanted

          cut(tile, dir)
        end
      rescue Contradiction
        found
      end

      private

      def linked_repairs(tile, dir, wanted)
        dup.link(tile, dir).repairs(wanted)
      rescue Contradiction
        []
      end

      # The loop rule. Linked traces form separate paths. A link may close a path into a loop
      # only when that loop covers every free tile, so a link between the two ends of a path is
      # cut until then.
      def joined(tile, neighbour)
        first = @ends[tile] || tile
        last = @ends[neighbour] || neighbour
        if first == neighbour # the link closed a loop
          raise Contradiction unless @links == @free.size

          return
        end

        @ends[first] = last
        @ends[last] = first
        shortcut = @direction[last - first]
        cut(first, shortcut) if shortcut && @links + 1 < @free.size
      end
    end

    # Part two without the queue: settles every free tile, sweep after sweep, until a sweep
    # decides nothing (every decision clears an open bit, so the sum of the masks drops).
    class SweepingCircuit < Circuit
      def deduce
        loop do
          open_before = @open.sum
          @free.each { |tile| settle(tile) }
          @queue.clear
          return self if @open.sum == open_before
        end
      end
    end
  end
end
