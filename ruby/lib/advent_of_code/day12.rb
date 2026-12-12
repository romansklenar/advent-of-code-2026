# frozen_string_literal: true

module AdventOfCode
  # Day 12: Unfathomable Workshop. Every room type has a template (a square grid of room names)
  # and a shape (a square grid of walls and floor). The workshop is room "T"'s template expanded
  # eight times (every name replaced by that room's template), then every name drawn as its
  # shape. Part one: the fewest steps from the left edge of that map to its right edge. Our map
  # is 19**10 cells wide, so it is never built. Notes and measurements: docs/day12.md.
  #
  # A block of level 0 is a room's shape; a block of level L is its template filled with blocks
  # of level L - 1. From outside, a block is only its ports (floor cells on its border that lead
  # to another port) and the walking distances between them: its Summary. Each level's
  # summaries are composed from the level below, so ten levels of small graphs replace the map.
  module Day12
    START = "T"
    EXPANSIONS = 8
    # Sides of a block. Opposite sides add up to 3.
    TOP = 0
    LEFT = 1
    RIGHT = 2
    BOTTOM = 3
    HEADER = /\ARoom "(.)":\z/

    Room = Struct.new(:template, :shape)

    module_function

    # Levels 1 to `expansions` for every room; the top level (the whole map) only for START.
    def part_one(input, expansions = EXPANSIONS)
      rooms = parse(input)
      below = levels(rooms, expansions) { |template, summaries| Composer.new(template, summaries).summary }
      Composer.new(rooms.fetch(START).template, below).summary.crossing
    end

    # Speed-first twin of part_one (see docs/day12.md): the same levels, composed by FastComposer.
    def part_one_fast(input, expansions = EXPANSIONS)
      rooms = parse(input)
      below = levels(rooms, expansions) { |template, summaries| FastComposer.new(template, summaries).summary }
      FastComposer.new(rooms.fetch(START).template, below).summary.crossing
    end

    # The first straightforward version: graph nodes named [row, col, port] in Hashes, Dijkstra
    # from every outer port, every room on every level.
    def part_one_naive(input, expansions = EXPANSIONS)
      summaries = levels(parse(input), expansions + 1) { |template, below| NaiveComposer.new(template, below).summary }
      summaries.fetch(START).crossing
    end

    # The summaries of every room after `count` levels of composing (level 0: the shapes).
    def levels(rooms, count)
      summaries = rooms.transform_values { |room| Summary.of_shape(room.shape) }
      count.times do
        below = summaries
        summaries = rooms.transform_values { |room| yield room.template, below }
      end
      summaries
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

    def validate(rooms)
      templates = rooms.values.map(&:template)
      shapes = rooms.values.map(&:shape)
      raise ArgumentError, "grids must be square and all the same size" unless uniform?(templates) && uniform?(shapes)
      raise ArgumentError, "a shape holds only # and ." unless shapes.join.delete("#.").empty?
      raise ArgumentError, "a template names an unknown room" unless templates.join.chars.uniq.all? { rooms.key?(it) }
    end

    def uniform?(grids)
      size = grids.first.size
      size.positive? && grids.all? { |grid| grid.size == size && grid.all? { |line| line.size == size } }
    end

    # What a block looks like from outside: `ports` are [side, offset along that side] pairs,
    # `distances[i][j]` the steps from port i to port j inside the block (nil: unreachable).
    # A port that leads to no other port is a dead end from outside, so it is dropped.
    class Summary
      attr_reader :size, :ports, :distances

      def initialize(size, ports, distances)
        live = ports.each_index.select { |i| distances[i].each_with_index.any? { |steps, j| steps && j != i } }
        @size = size
        @ports = live.map { |i| ports[i] }
        @distances = live.map { |i| live.map { |j| distances[i][j] } }
      end

      # Level 0: a breadth-first search over the shape's floor from every floor cell on its border.
      # (A floor cell in a corner is a port of both its sides.) Cells are numbered row by row and
      # `floor` tells which are floor: ten times faster than a Hash of [row, col] (docs/day12.md).
      def self.of_shape(shape)
        size = shape.size
        floor = shape.join.chars.map { it == "." }
        cells = (TOP..BOTTOM).to_a.product((0...size).to_a).to_h { |port| [port, cell(*port, size)] }
        cells.select! { |_, cell| floor[cell] }
        distances = cells.map do |_, start|
          steps = flood(floor, size, start)
          cells.map { |_, cell| steps[cell] }
        end
        new(size, cells.keys, distances)
      end

      # The cell at `offset` along `side` of a size x size grid. Cells are numbered row by row.
      def self.cell(side, offset, size)
        case side
        when TOP then offset
        when LEFT then offset * size
        when RIGHT then (offset * size) + size - 1
        else ((size - 1) * size) + offset
        end
      end

      # Steps from `start` to every cell (nil: a wall, or floor it cannot reach).
      def self.flood(floor, size, start)
        steps = Array.new(floor.size)
        steps[start] = 0
        queue = [start]
        until queue.empty?
          cell = queue.shift
          neighbours(cell, size).each do |neighbour|
            next if steps[neighbour] || !floor[neighbour]

            steps[neighbour] = steps[cell] + 1
            queue << neighbour
          end
        end
        steps
      end

      def self.neighbours(cell, size)
        row, col = cell.divmod(size)
        [(cell - size if row.positive?), (cell + size if row < size - 1),
         (cell - 1 if col.positive?), (cell + 1 if col < size - 1)].compact
      end

      # The fewest steps from a port on the left to a port on the right, nil if there is none.
      def crossing
        lefts = ports.each_index.select { |i| ports[i][0] == LEFT }
        rights = ports.each_index.select { |i| ports[i][0] == RIGHT }
        lefts.product(rights).filter_map { |from, to| distances[from][to] }.min
      end
    end

    # One block of the next level: a graph of every port of every sub-block, joined by the
    # distances inside each sub-block and by one step between facing ports of neighbours.
    # Dijkstra from the ports on the outer border gives the new block's Summary.
    class Composer
      def initialize(template, below)
        @blocks = template.map { |names| names.each_char.map { |name| below.fetch(name) } }
        # Nodes are numbered: the ports of the sub-block at (row, col) are @first[row][col] + i.
        @count = 0
        @first = @blocks.map { |line| line.map { |block| (@count += block.ports.size) - block.ports.size } }
      end

      def summary
        outer = outer_ports.sort!
        sub_size = @blocks[0][0].size
        Summary.new(@blocks.size * sub_size, outer.map(&:first), distances(graph, outer.map(&:last)))
      end

      private

      def node(row, col, port) = @first[row][col] + port
      def table = Array.new(@count)

      # { node => [[neighbour, steps], ...] }
      def graph
        edges = table
        each_port do |block, row, col, i|
          from = node(row, col, i)
          list = edges[from] ||= []
          block.distances[i].each_with_index { |steps, j| list << [node(row, col, j), steps] if steps && j != i }
          to = facing(row, col, block.ports[i]) or next
          list << [to, 1]
          (edges[to] ||= []) << [from, 1]
        end
        edges
      end

      def each_port
        @blocks.each_with_index do |line, row|
          line.each_with_index { |block, col| block.ports.each_index { |i| yield block, row, col, i } }
        end
      end

      # The neighbour's port facing `port` across a right or bottom side, or nil. (Each link is
      # made once, from its left or upper end.)
      def facing(row, col, port)
        side, offset = port
        return unless [RIGHT, BOTTOM].include?(side)

        row, col = side == RIGHT ? [row, col + 1] : [row + 1, col]
        return unless row < @blocks.size && col < @blocks.size

        j = @blocks[row][col].ports.index([3 - side, offset])
        node(row, col, j) if j
      end

      # [[side, offset], node] for every port on the border of the whole block.
      def outer_ports
        last = @blocks.size - 1
        ports = []
        each_port do |block, row, col, i|
          side, offset = block.ports[i]
          along, across = [TOP, BOTTOM].include?(side) ? [col, row] : [row, col]
          next unless across == ([TOP, LEFT].include?(side) ? 0 : last)

          ports << [[side, (along * block.size) + offset], node(row, col, i)]
        end
        ports
      end

      # Dijkstra from every outer port but the last: the graph is undirected, so the last row
      # of the distance matrix is its last column.
      def distances(edges, nodes)
        rows = nodes[0...-1].map do |source|
          steps = shortest_steps(edges, source)
          nodes.map { |target| steps[target] }
        end
        rows << (rows.map(&:last) << 0) unless nodes.empty?
        rows
      end

      # Steps from `source` to every node (nil: unreachable). The queue is sorted by steps.
      def shortest_steps(edges, source)
        steps = table
        steps[source] = 0
        queue = [[0, source]]
        until queue.empty?
          distance, node = queue.shift
          next if distance > steps[node]

          edges[node].each do |neighbour, weight|
            candidate = distance + weight
            next if steps[neighbour] && steps[neighbour] <= candidate

            steps[neighbour] = candidate
            push(queue, candidate, neighbour)
          end
        end
        steps
      end

      # Keeps the queue sorted: a new entry goes after the entries with as many steps or fewer.
      def push(queue, steps, node)
        queue.insert(queue.bsearch_index { |(queued, _)| queued > steps } || queue.size, [steps, node])
      end
    end

    # The same graph, but the Dijkstra queue holds plain Integers, steps * node count + node,
    # which sort like the [steps, node] pairs they replace: no pair is allocated and
    # `bsearch_index` compares Integers. A `while` loop with `/` and `%`: `each` with `divmod`
    # (which allocates a pair again) measured slower (docs/day12.md). The keys must stay below
    # 2**63 for Spinel: at most 6.3 * 10**17 on our input.
    class FastComposer < Composer
      private

      def shortest_steps(edges, source)
        count = edges.size
        steps = Array.new(count)
        steps[source] = 0
        queue = [source]
        until queue.empty?
          first = queue.shift
          node = first % count
          relax(edges[node], steps, queue, first / count) if first / count == steps[node]
        end
        steps
      end

      def relax(edges, steps, queue, distance)
        index = 0
        while index < edges.size
          neighbour, weight = edges[index]
          candidate = distance + weight
          if steps[neighbour].nil? || candidate < steps[neighbour]
            steps[neighbour] = candidate
            key = (candidate * steps.size) + neighbour
            queue.insert(queue.bsearch_index { it > key } || queue.size, key)
          end
          index += 1
        end
      end
    end

    # The first version: nodes are [row, col, port] arrays kept in Hashes, and every outer port
    # gets its own Dijkstra.
    class NaiveComposer < Composer
      private

      def node(row, col, port) = [row, col, port]
      def table = {}

      def distances(edges, nodes)
        nodes.map do |source|
          steps = shortest_steps(edges, source)
          nodes.map { |target| steps[target] }
        end
      end
    end
  end
end
