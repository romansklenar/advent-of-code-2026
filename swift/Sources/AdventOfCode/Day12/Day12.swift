enum Day12 {
    static let day = Day(12, parts: [Part(naive: partOneNaive, reference: partOne)])

    static let expansions = 8

    // MARK: Reference: describe a block by the steps between its four doors, level by level

    static func partOne(_ input: String) throws -> Int { try fewestSteps(input, expansions: expansions) }

    /// A cell of a mundane diagram is a block of level 0, the diagram a block of level 1, and a
    /// recursive diagram filled with blocks of one level is a block of the next.
    static func fewestSteps(_ input: String, expansions: Int) throws -> Int {
        let schematic = try Schematic(input)
        let rooms = schematic.rooms

        // From the top down: the rooms that occur in the workshop on each level above 0.
        var needed = [Set([schematic.workshop])]
        for _ in 0...expansions { needed.append(Set(needed.last!.flatMap { rooms[$0].recursive })) }

        let cells = [Block.wall, Block.empty]
        var blocks = rooms.map { _ in Block.wall }
        for room in needed.removeLast() {
            blocks[room] = try block(of: cells, laidOut: rooms[room].mundane, side: schematic.side)
        }
        for level in needed.reversed() {
            let children = blocks
            for room in level {
                blocks[room] = try block(of: children, laidOut: rooms[room].recursive, side: schematic.side)
            }
        }
        guard let steps = blocks[schematic.workshop][.west, .east] else { throw AoCError.noAnswer }
        return steps
    }

    /// The way through the middle of a side of a block.
    enum Door: Int, CaseIterable {
        case north, east, south, west

        var opposite: Door { Door(rawValue: (rawValue + 2) % 4)! }
    }

    /// A square part of the map as seen from outside: the fewest steps inside it between each two
    /// of its doors, nil where there is no way.
    struct Block {
        private var steps: [Int?]

        static let wall = Block(steps: Array(repeating: nil, count: 16))
        static let empty = Block(steps: Array(repeating: 0, count: 16))

        subscript(from: Door, to: Door) -> Int? {
            get { steps[from.rawValue * 4 + to.rawValue] }
            set { steps[from.rawValue * 4 + to.rawValue] = newValue }
        }
    }

    /// The block made of `side` × `side` children; `layout` holds their indices.
    private static func block(of children: [Block], laidOut layout: [Int], side: Int) throws -> Block {
        let graph = DoorGraph(children: children, layout: layout, side: side)
        guard !graph.hasSideEntrance else {
            throw AoCError.unsupported("a room can be crossed through an opening off the middle of a side")
        }
        var block = Block.wall
        // Steps are symmetric, so the fourth door needs no search of its own.
        for from in [Door.north, .east, .south] {
            let steps = try graph.steps(from: graph.middle(of: from))
            for to in Door.allCases {
                block[from, to] = steps[graph.middle(of: to)]
                block[to, from] = block[from, to]
            }
        }
        return block
    }

    /// The doors of a block's children, numbered 4 · child + door, with the steps between them.
    struct DoorGraph {
        var children: [Block]
        var layout: [Int]
        var side: Int

        /// The child door in the middle of one side of the whole block.
        func middle(of door: Door) -> Int { outer(door, side / 2) }

        /// The `i`th child door along one side of the whole block.
        func outer(_ door: Door, _ i: Int) -> Int {
            let child =
                switch door {
                case .north: i
                case .east: i * side + side - 1
                case .south: (side - 1) * side + i
                case .west: i * side
                }
            return child * 4 + door.rawValue
        }

        /// Calls `visit` for each door one move away: through the child, or across to its neighbour.
        @inline(__always)
        func forEachNeighbor(of node: Int, _ visit: (_ next: Int, _ steps: Int) throws -> Void) rethrows {
            let (child, door) = (node / 4, Door(rawValue: node % 4)!)
            let block = children[layout[child]]
            for other in Door.allCases where other != door {
                if let steps = block[door, other] { try visit(child * 4 + other.rawValue, steps) }
            }
            let neighbour: Int? =
                switch door {
                case .north: child >= side ? child - side : nil
                case .east: child % side < side - 1 ? child + 1 : nil
                case .south: child < side * (side - 1) ? child + side : nil
                case .west: child % side > 0 ? child - 1 : nil
                }
            if let neighbour { try visit(neighbour * 4 + door.opposite.rawValue, 1) }
        }

        /// Whether an opening off the middle of a side leads to another opening. Four doors would
        /// then not describe the block.
        var hasSideEntrance: Bool {
            var groups = DisjointSets(count: layout.count * 4)
            for node in 0..<layout.count * 4 {
                forEachNeighbor(of: node) { next, _ in groups.join(node, next) }
            }
            var openings = [Int](repeating: 0, count: layout.count * 4)
            for door in Door.allCases {
                for i in 0..<side { openings[groups.find(outer(door, i))] += 1 }
            }
            return Door.allCases.contains { door in
                (0..<side).contains { $0 != side / 2 && openings[groups.find(outer(door, $0))] > 1 }
            }
        }

        /// Dijkstra: the fewest steps from `start` to every door, nil where there is no way.
        func steps(from start: Int) throws -> [Int?] {
            var best = [Int?](repeating: nil, count: layout.count * 4)
            best[start] = 0
            var queue = Heap()
            queue.push((0, start))
            while let (steps, node) = queue.popMin() {
                if steps > best[node]! { continue }  // a shorter way was found meanwhile
                try forEachNeighbor(of: node) { next, more in
                    let total = try steps.adding(more)
                    if let known = best[next], known <= total { return }
                    best[next] = total
                    queue.push((total, next))
                }
            }
            return best
        }
    }

    struct DisjointSets {
        private var parent: [Int]

        init(count: Int) { parent = Array(0..<count) }

        mutating func find(_ item: Int) -> Int {
            var item = item
            while parent[item] != item {
                parent[item] = parent[parent[item]]
                item = parent[item]
            }
            return item
        }

        mutating func join(_ a: Int, _ b: Int) { parent[find(a)] = find(b) }
    }

    /// A binary min-heap by `steps`; the standard library has none.
    struct Heap {
        typealias Item = (steps: Int, node: Int)
        private var items: [Item] = []

        mutating func push(_ item: Item) {
            var i = items.count
            items.append(item)
            while i > 0, items[i].steps < items[(i - 1) / 2].steps {
                items.swapAt(i, (i - 1) / 2)
                i = (i - 1) / 2
            }
        }

        mutating func popMin() -> Item? {
            guard let last = items.popLast() else { return nil }
            guard let first = items.first else { return last }
            items[0] = last
            var i = 0
            while true {
                var child = 2 * i + 1
                if child + 1 < items.count, items[child + 1].steps < items[child].steps { child += 1 }
                guard child < items.count, items[child].steps < items[i].steps else { return first }
                items.swapAt(i, child)
                i = child
            }
        }
    }

    // MARK: Naive: draw the whole map and search it

    /// Enough for two expansions of 5 × 5 diagrams. The real eight are never drawn, only fewer in tests.
    static let largestNaiveMap = 1_000_000

    static func partOneNaive(_ input: String) throws -> Int {
        try fewestStepsNaive(input, expansions: expansions)
    }

    static func fewestStepsNaive(_ input: String, expansions: Int) throws -> Int {
        let schematic = try Schematic(input)
        var side = schematic.side
        for _ in 0...expansions { side = try side.multiplied(by: schematic.side) }
        guard try side.multiplied(by: side) <= largestNaiveMap else {
            throw AoCError.unsupported("the map is too large to draw")
        }

        var map = [[schematic.workshop]]
        for _ in 0...expansions { map = schematic.deploy(map, \.recursive) }
        map = schematic.deploy(map, \.mundane)

        // Breadth-first, one step per round.
        var frontier = (0..<side).map { (row: $0, column: 0) }.filter { map[$0.row][0] == 1 }
        for (row, column) in frontier { map[row][column] = 0 }
        var steps = 0
        while !frontier.isEmpty {
            if frontier.contains(where: { $0.column == side - 1 }) { return steps }
            var next: [(row: Int, column: Int)] = []
            for (row, column) in frontier {
                for (r, c) in [(row - 1, column), (row + 1, column), (row, column - 1), (row, column + 1)]
                where map.indices.contains(r) && map.indices.contains(c) && map[r][c] == 1 {
                    map[r][c] = 0  // seen
                    next.append((r, c))
                }
            }
            frontier = next
            steps += 1
        }
        throw AoCError.noAnswer
    }

    // MARK: Shared

    struct Room {
        /// The rooms this one is made of, row by row, as indices into `Schematic.rooms`.
        var recursive: [Int]
        /// The cells row by row: 0 a wall, 1 empty space.
        var mundane: [Int]
    }

    struct Schematic {
        /// The side of every diagram; odd, so that every side has a middle.
        let side: Int
        let rooms: [Room]
        /// The index of room `T`.
        let workshop: Int

        init(_ input: String) throws {
            let title = Array("Room \"".utf8)
            var texts: [(name: UInt8, diagrams: [Substring.UTF8View])] = []
            for line in input.utf8.split(separator: UInt8(ascii: "\n")).map(Day12.trimmed) where !line.isEmpty
            {
                if line.starts(with: title) {
                    let rest = Array(line.dropFirst(title.count))
                    guard rest.count == 3, rest[1...].elementsEqual("\":".utf8) else {
                        throw AoCError.malformed("not a room title: \(Substring(line))")
                    }
                    texts.append((rest[0], []))
                } else if texts.isEmpty {
                    throw AoCError.malformed("text before the first room")
                } else {
                    texts[texts.count - 1].diagrams.append(line)
                }
            }
            guard let first = texts.first else { throw AoCError.noAnswer }

            let side = first.diagrams.count / 2
            guard side % 2 == 1,
                texts.allSatisfy({
                    $0.diagrams.count == 2 * side && $0.diagrams.allSatisfy { $0.count == side }
                })
            else { throw AoCError.malformed("the diagrams are not squares of one odd side") }

            let names = texts.map(\.name)
            let index = Dictionary(zip(names, 0...), uniquingKeysWith: { first, _ in first })
            guard index.count == names.count else { throw AoCError.malformed("a room described twice") }
            guard let workshop = index[UInt8(ascii: "T")] else { throw AoCError.malformed("no room T") }

            func read(_ diagram: ArraySlice<Substring.UTF8View>, _ key: [UInt8: Int]) throws -> [Int] {
                try diagram.joined().map { symbol in
                    guard let value = key[symbol] else {
                        throw AoCError.malformed("unknown symbol \(Unicode.Scalar(symbol))")
                    }
                    return value
                }
            }
            let cells = [UInt8(ascii: "#"): 0, UInt8(ascii: "."): 1]
            self.side = side
            self.workshop = workshop
            rooms = try texts.map {
                Room(
                    recursive: try read($0.diagrams[..<side], index),
                    mundane: try read($0.diagrams[side...], cells))
            }
        }

        /// Replaces every room of `map` with one of its diagrams.
        func deploy(_ map: [[Int]], _ diagram: KeyPath<Room, [Int]>) -> [[Int]] {
            map.flatMap { row in
                (0..<side).map { line in
                    row.flatMap { rooms[$0][keyPath: diagram][line * side..<(line + 1) * side] }
                }
            }
        }
    }

    /// Without the white space around it, also the `\r` of a `\r\n`.
    private static func trimmed(_ line: Substring.UTF8View) -> Substring.UTF8View {
        let isBlank = { (byte: UInt8) in byte <= UInt8(ascii: " ") }
        guard let last = line.lastIndex(where: { !isBlank($0) }) else { return line[..<line.startIndex] }
        return line[...last].drop(while: isBlank)
    }
}
