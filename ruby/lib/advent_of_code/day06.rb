# frozen_string_literal: true

module AdventOfCode
  # Day 6: Obscured Airfield. The input lists which lights of a square grid are wired to which
  # (every light to its orthogonal neighbours), in scrambled order. Part one: the ID of the light
  # in the very middle. Part two: pinning lights 1, 2 and 3 to given coordinates fixes how the grid
  # is turned and flipped; report where light 2026 lands, as "x,y".
  # Notes and measurements: docs/day06.md.
  module Day06
    ANCHORS = { 1 => [47, 30], 2 => [29, 59], 3 => [56, 35] }.freeze
    TARGET = 2026

    # The 8 ways to turn and flip the grid, as matrices [a, b, c, d]: (x, y) -> (ax + by, cx + dy).
    ORIENTATIONS = [1, -1].product([1, -1]).flat_map { |p, q| [[p, 0, 0, q], [0, p, q, 0]] }.freeze

    module_function

    def part_one(input)
      graph = wiring(input)
      side = square_side(graph.compact.size) or return
      middle(graph, side) if side.odd?
    end

    def part_two(input) = locate(input, ANCHORS, TARGET)
    def part_two_naive(input) = locate_naive(input, ANCHORS, TARGET)

    # Where `target` sits, given where the anchors ({ light => [x, y] }) are. Separate from
    # part_two so the tests can use the example's anchors.
    def locate(input, anchors, target)
      graph = wiring(input)
      side = square_side(graph.compact.size) or return
      rows = layout(graph, corner(graph), side)
      spots = [*anchors.keys, target].to_h { |light| [light, position(rows, light)] }
      place(spots, anchors, target)
    end

    # The first straightforward version: a Hash of wires, lay out the whole grid, then read the
    # middle off it, or the position of every light.
    def part_one_naive(input)
      grid = grid_naive(wiring_naive(input)) or return
      grid[grid.size / 2][grid.size / 2] if grid.size.odd?
    end

    def locate_naive(input, anchors, target)
      grid = grid_naive(wiring_naive(input)) or return
      spots = {}
      grid.each_with_index { |row, y| row.each_with_index { |light, x| spots[light] = [x, y] } }
      place(spots, anchors, target)
    end

    # The wires as an Array indexed by light ID: wiring[light] lists the lights wired to it, both
    # ways round (the input names each wire once); nil for IDs that are not lights. IDs are small,
    # so this beats a Hash, see docs/day06.md.
    def wiring(input)
      graph = []
      input.each_line(chomp: true) do |line|
        next if line.strip.empty?

        light, others = line.split("-", 2)
        light = light.to_i
        wired = graph[light] ||= []
        others&.split(",") do |other|
          other = other.to_i
          wired << other
          (graph[other] ||= []) << light
        end
      end
      graph
    end

    def square_side(count)
      side = Integer.sqrt(count)
      side if side.positive? && side * side == count
    end

    # Walk the diagonal from a corner to the middle. The two lights ahead of `here` are its
    # neighbours that are not neighbours of the previous diagonal light; the next diagonal light
    # is their common neighbour on the far side.
    def middle(graph, side)
      previous = nil
      here = corner(graph)
      (side / 2).times do
        left, right = graph[here] - (previous ? graph[previous] : [])
        previous = here
        here = (graph[left] & graph[right]).find { |light| light != previous }
      end
      here
    end

    # The grid as rows of IDs, top edge first; then the light below each light is its only
    # neighbour not placed yet. `placed` is indexed by ID like the wiring.
    def layout(graph, corner, side)
      rows = [top_edge(graph, corner, side)]
      placed = []
      while rows.size < side
        rows.last.each { |light| placed[light] = true }
        rows << rows.last.map { |light| graph[light].find { |other| !placed[other] } }
      end
      rows
    end

    def corner(graph) = graph.index { |wired| wired && wired.size <= 2 }

    # Walk along the edge from a corner: edge lights have fewer than four wires.
    def top_edge(graph, corner, side)
      top = [corner]
      top << graph[top.last].find { |light| graph[light].size < 4 && !top.include?(light) } while top.size < side
      top
    end

    # [x, y] of a light in the rows, nil when it is not there.
    def position(rows, light)
      y = rows.index { |row| row.include?(light) } or return
      [rows[y].index(light), y]
    end

    # Where `target` lands once every anchor sits at its coordinates, as "x,y". `spots` maps
    # lights to their [x, y] in our own layout. nil when a light is missing, or when the anchors
    # fit no orientation, or fit several that disagree about the target (anchors in a line).
    def place(spots, anchors, target)
      return unless [target, *anchors.keys].all? { |light| spots[light] }

      landings = ORIENTATIONS.filter_map do |matrix|
        shifts = anchors.map { |light, spot| subtract(spot, turn(matrix, spots[light])) }.uniq
        add(turn(matrix, spots[target]), shifts.first) if shifts.one?
      end.uniq
      landings.first.join(",") if landings.one?
    end

    def turn((a, b, c, d), (x, y)) = [(a * x) + (b * y), (c * x) + (d * y)]
    def add((x, y), (dx, dy)) = [x + dx, y + dy]
    def subtract((x, y), (dx, dy)) = [x - dx, y - dy]

    # { light => [wired lights] }, both ways round.
    def wiring_naive(input)
      graph = Hash.new { |hash, light| hash[light] = [] }
      input.each_line do |line|
        light, others = line.strip.split("-")
        next unless light

        wired = others.to_s.split(",").map(&:to_i)
        graph[light.to_i].concat(wired)
        wired.each { |other| graph[other] << light.to_i }
      end
      graph
    end

    def grid_naive(graph)
      side = square_side(graph.size) or return
      layout(graph, graph.each_key.find { |light| graph[light].size <= 2 }, side)
    end
  end
end
