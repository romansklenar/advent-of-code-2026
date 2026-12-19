# frozen_string_literal: true

module AdventOfCode
  # Day 6: Obscured Airfield. The input lists which lights of a square grid are wired to which
  # (every light to its orthogonal neighbours), in scrambled order. Part one: the ID of the light
  # in the very middle. Part two: pinning lights 1, 2 and 3 to given coordinates fixes how the grid
  # is turned and flipped; report where light 2026 lands, as "x,y".
  # Notes and measurements: docs/day06.md.
  module Day06
    # A spot on the grid is the Complex number x + yi.
    ANCHORS = { 1 => Complex(47, 30), 2 => Complex(29, 59), 3 => Complex(56, 35) }.freeze
    TARGET = 2026

    # The 8 ways to turn and flip the grid. A quarter turn is a multiplication by i and a flip
    # (y -> -y) is the complex conjugate, so each way is a rotation, with or without a flip first.
    ORIENTATIONS = [1, 1i, -1, -1i].product([false, true]).freeze

    NOT_A_GRID = "the wiring is not a square grid"

    module_function

    def part_one(input)
      grid = layout(wiring(input)) or return
      grid[grid.size / 2] if grid.size.odd? # row by row, so the middle cell is the middle light
    end

    def part_two(input) = locate(input, ANCHORS, TARGET)

    # Where `target` sits, given where the anchors ({ light => x + yi }) are. Separate from
    # part_two so the tests can use the example's anchors.
    def locate(input, anchors, target)
      grid = layout(wiring(input)) or return
      side = Integer.sqrt(grid.size)
      spots = grid.each_with_index.to_h { |light, cell| [light, spot(cell, side)] }
      place(spots, anchors, target)
    end

    # { light => [wired lights] } from `ID-ID,ID,...` lines, both ways round, each wire once (the
    # puzzle names it once, but it may come from both ends or twice in a list). Blank lines,
    # surrounding spaces and CRLF are skipped; a line without wires, an ID that is not a number
    # or a light wired to itself is malformed.
    def wiring(input)
      graph = {}
      input.split.each do |line|
        light, others = line.split("-", 2)
        raise ArgumentError, "not a wiring line: #{line.inspect}" if others.nil? || others.empty?

        light = Integer(light, 10)
        others.split(",", -1).each { |other| wire(graph, light, Integer(other, 10)) }
      end
      graph
    end

    def wire(graph, light, other)
      raise ArgumentError, "light #{light} is wired to itself" if light == other

      wired = graph[light] ||= []
      return if wired.include?(other)

      wired << other
      (graph[other] ||= []) << light
    end

    # The lights row by row, top row first, as one list: cell `row * side + col`. Nil for no
    # lights at all. The top row runs along an edge from a corner (the first light with two
    # wires): each next light is the first unplaced neighbour with at most three wires. Every later
    # light is the first unplaced neighbour of the light above it; in a grid that is the only one.
    # `check` then proves that every wire joins neighbouring cells, so a wiring where a choice
    # mattered (or any other non-grid) is an ArgumentError instead of a wrong answer.
    def layout(graph)
      return if graph.empty?

      side = side_of(graph)
      corner = graph.each_key.find { |light| graph[light].size == 2 } or raise ArgumentError, NOT_A_GRID
      grid = [corner]
      placed = { corner => true }
      (1...(side * side)).each do |cell|
        light = next_light(graph, grid, placed, cell, side) or raise ArgumentError, NOT_A_GRID
        placed[light] = true
        grid << light
      end
      check(graph, grid, side)
    end

    # The light for `cell`: in the top row the first unplaced edge light (at most three wires)
    # next to the one on its left, below it the first unplaced neighbour of the light above.
    def next_light(graph, grid, placed, cell, side)
      return graph[grid[cell - side]].find { |other| !placed[other] } if cell >= side

      graph[grid[cell - 1]].find { |other| !placed[other] && graph[other].size <= 3 }
    end

    # The side of the square: n * n lights and 2 * n * (n - 1) wires, or an ArgumentError.
    def side_of(graph)
      side = Integer.sqrt(graph.size)
      wires = graph.each_value.sum(&:size) / 2
      raise ArgumentError, NOT_A_GRID unless side * side == graph.size && wires == 2 * side * (side - 1)

      side
    end

    # `grid` when every wire joins two cells next to each other, else an ArgumentError.
    def check(graph, grid, side)
      spots = grid.each_with_index.to_h { |light, cell| [light, spot(cell, side)] }
      neighbours = graph.all? { |light, wired| wired.all? { |other| (spots[light] - spots[other]).abs2 == 1 } }
      raise ArgumentError, NOT_A_GRID unless neighbours

      grid
    end

    # x + yi of a cell numbered row by row.
    def spot(cell, side) = Complex(cell % side, cell / side)

    # Where `target` lands once every anchor sits at its spot, as "x,y". `spots` maps lights to
    # where they are in our own layout. An orientation fits when it moves every anchor by the same
    # shift. nil when a light is missing, or when the anchors fit no orientation, or fit several
    # that disagree about the target (anchors in a line).
    def place(spots, anchors, target)
      return unless [target, *anchors.keys].all? { |light| spots[light] }

      landings = ORIENTATIONS.filter_map do |orientation|
        shifts = anchors.map { |light, spot| spot - orient(spots[light], orientation) }.uniq
        orient(spots[target], orientation) + shifts.first if shifts.one?
      end.uniq
      landings.first.rect.join(",") if landings.one?
    end

    def orient(spot, (rotation, flip)) = (flip ? spot.conj : spot) * rotation
  end
end
