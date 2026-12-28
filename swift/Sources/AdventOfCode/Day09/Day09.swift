enum Day09 {
    static let day = Day(
        9,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ],
        examples: [3, 3])

    /// A set of sides of a tile. The shape of a trace is the two sides it connects.
    struct Sides: OptionSet, Hashable {
        let rawValue: UInt8

        static let up = Sides(rawValue: 1)
        static let right = Sides(rawValue: 2)
        static let down = Sides(rawValue: 4)
        static let left = Sides(rawValue: 8)
        static let all: Sides = [.up, .right, .down, .left]
        static let each: [Sides] = [.up, .right, .down, .left]

        var count: Int { rawValue.nonzeroBitCount }
        /// For a single side: the same border seen from the neighbour.
        var opposite: Sides { Sides(rawValue: rawValue < 4 ? rawValue << 2 : rawValue >> 2) }
    }

    /// The shapes with their print times.
    static let shapes: [(symbol: Character, sides: Sides, time: Int)] = [
        ("|", [.up, .down], 2), ("-", [.left, .right], 3), ("F", [.down, .right], 5),
        ("7", [.down, .left], 7), ("L", [.up, .right], 11), ("J", [.up, .left], 13),
    ]

    // MARK: Reference: decide connections, let each one force others, guess what is left

    static func partOne(_ input: String) throws -> Int {
        var wiring = Wiring(try Board(input), singleLoop: false)
        guard wiring.connectSketch() else { throw AoCError.noAnswer }
        return wiring.printTime
    }

    static func partTwo(_ input: String) throws -> Int {
        let board = try Board(input)
        guard board.hasBalancedColours else { throw AoCError.noAnswer }
        var wiring = Wiring(board, singleLoop: true)
        guard wiring.traceCount > 0, wiring.connectSketch(), let time = try wiring.printTimeOfOnlyLoop()
        else {
            throw AoCError.noAnswer
        }
        return time
    }

    /// How many connections part two guesses before it gives up: the search is exponential at worst.
    static let guessLimit = 1 << 20

    /// The connections between neighbouring traces, as far as they are known.
    private struct Wiring {
        private let board: Board
        /// Part two's rule: all traces form one loop.
        private let singleLoop: Bool
        let traceCount: Int
        /// Per tile: the sides that certainly connect, and those that still can (a superset).
        private var connected: [Sides]
        private var possible: [Sides]
        /// For both ends of a path of connected traces the opposite end (a lone trace: itself).
        /// Out of date for the traces inside a path, which cannot connect to anything any more.
        private var otherEnd: [Int]
        private var connections = 0
        /// Traces to check. Entries left over from a guess that failed are harmless.
        private var pending: [Int] = []
        /// All changes in order, so that a guess can be taken back without copying the board.
        private var changes: [Change] = []
        /// The traces still open when the search starts, the only ones it has to look at.
        private var openTraces: [Int] = []

        private enum Change {
            case connected(Int, Sides, otherEnds: (Int, Int))
            case ruledOut(Int, Sides)
        }

        init(_ board: Board, singleLoop: Bool) {
            self.board = board
            self.singleLoop = singleLoop
            traceCount = board.tiles.count { $0 != .obstruction }
            connected = Array(repeating: [], count: board.tiles.count)
            possible = board.tiles.map { $0 == .obstruction ? [] : .all }
            otherEnd = Array(board.tiles.indices)
        }

        /// Enters the sketch with everything that follows from it. False: it contradicts itself.
        mutating func connectSketch() -> Bool {
            for (tile, content) in board.tiles.enumerated() where content != .obstruction {
                for side in Sides.each where board.tiles[board.neighbour(of: tile, side)] == .obstruction {
                    possible[tile].remove(side)
                }
                pending.append(tile)
            }
            for (tile, content) in board.tiles.enumerated() {
                guard case .trace(let shape) = content else { continue }
                for side in Sides.each where shape.contains(side) {
                    guard connect(tile, side) else { return false }
                }
            }
            return followUp()
        }

        /// The print time of all traces whose shape is known.
        var printTime: Int { board.printTime { connected[$0] } }

        /// Connects two neighbours. False: a contradiction.
        private mutating func connect(_ tile: Int, _ side: Sides) -> Bool {
            if connected[tile].contains(side) { return true }
            let next = board.neighbour(of: tile, side)
            guard possible[tile].contains(side), connected[tile].count < 2, connected[next].count < 2 else {
                return false
            }
            let ends = (otherEnd[tile], otherEnd[next])
            if singleLoop && ends.0 == next && connections + 1 < traceCount { return false }

            connected[tile].insert(side)
            connected[next].insert(side.opposite)
            connections += 1
            otherEnd[ends.0] = ends.1
            otherEnd[ends.1] = ends.0
            changes.append(.connected(tile, side, otherEnds: ends))
            pending.append(tile)
            pending.append(next)

            // The ends of a path must not meet while other traces are left.
            if singleLoop && connections + 1 < traceCount,
                let side = board.side(from: ends.0, to: ends.1), !connected[ends.0].contains(side)
            {
                ruleOut(ends.0, side)
            }
            return true
        }

        private mutating func ruleOut(_ tile: Int, _ side: Sides) {
            guard possible[tile].contains(side) else { return }
            let next = board.neighbour(of: tile, side)
            possible[tile].remove(side)
            possible[next].remove(side.opposite)
            changes.append(.ruledOut(tile, side))
            pending.append(tile)
            pending.append(next)
        }

        /// Applies "exactly two sides connect" until nothing changes. False: a contradiction.
        private mutating func followUp() -> Bool {
            while let tile = pending.popLast() {
                if possible[tile].count < 2 { return false }
                let open = possible[tile].subtracting(connected[tile])
                if connected[tile].count == 2 {
                    for side in Sides.each where open.contains(side) { ruleOut(tile, side) }
                } else if possible[tile].count == 2 {
                    for side in Sides.each where open.contains(side) {
                        guard connect(tile, side) else { return false }
                    }
                }
            }
            return true
        }

        /// Guesses connections that nothing forces, and goes on after the first loop to see that
        /// there is no other. Nil: no loop, or several. The stack of guesses is an array, because a
        /// large board could need more of them than recursion has room for.
        mutating func printTimeOfOnlyLoop() throws -> Int? {
            var time: Int?
            var guessesLeft = guessLimit
            var guesses: [(tile: Int, side: Sides, changesBefore: Int)] = []
            var consistent = true
            openTraces = possible.indices.filter { possible[$0] != connected[$0] }
            while true {
                if consistent, let (tile, side) = undecided() {
                    guessesLeft -= 1
                    if guessesLeft < 0 { throw AoCError.unsupported("too many guesses") }
                    guesses.append((tile, side, changes.count))
                    consistent = connect(tile, side) && followUp()
                    continue
                }
                if consistent {
                    if time != nil { return nil }
                    time = printTime
                }
                guard let guess = guesses.popLast() else { return time }
                undo(to: guess.changesBefore)
                ruleOut(guess.tile, guess.side)
                consistent = followUp()
            }
        }

        /// An open side, at the end of a path when there is one: there a guess decides the most.
        private func undecided() -> (Int, Sides)? {
            let open = { possible[$0].subtracting(connected[$0]) }
            guard
                let tile = openTraces.first(where: { !open($0).isEmpty && !connected[$0].isEmpty })
                    ?? openTraces.first(where: { !open($0).isEmpty })
            else { return nil }
            return Sides.each.first(where: open(tile).contains).map { (tile, $0) }
        }

        private mutating func undo(to count: Int) {
            while changes.count > count, let change = changes.popLast() {
                switch change {
                case .connected(let tile, let side, let ends):
                    let next = board.neighbour(of: tile, side)
                    connected[tile].remove(side)
                    connected[next].remove(side.opposite)
                    connections -= 1
                    otherEnd[ends.0] = tile
                    otherEnd[ends.1] = next
                case .ruledOut(let tile, let side):
                    possible[tile].insert(side)
                    possible[board.neighbour(of: tile, side)].insert(side.opposite)
                }
            }
        }
    }

    // MARK: Naive: cross out shapes that do not fit a neighbour, try the rest one by one

    /// The shapes each tile can still have; none for an obstruction.
    private typealias Candidates = [Set<Sides>]

    static func partOneNaive(_ input: String) throws -> Int {
        let board = try Board(input)
        guard let candidates = crossOut(candidates(board), board) else { throw AoCError.noAnswer }
        return board.printTime { candidates[$0].count == 1 ? candidates[$0].first : nil }
    }

    /// How many tiles part two copies before it gives up: every attempt copies the board, and all
    /// attempts on the way to a complete board are in memory at once.
    private static let naiveLimit = 200_000

    static func partTwoNaive(_ input: String) throws -> Int {
        let board = try Board(input)
        // At least one, so that a board without a choice is solved at any size.
        var attempts = 1 + naiveLimit / board.tiles.count
        let loops = try loops(candidates(board), board, &attempts)
        guard loops.count == 1 else { throw AoCError.noAnswer }
        return board.printTime { loops[0][$0].first }
    }

    private static func candidates(_ board: Board) -> Candidates {
        board.tiles.map { tile in
            switch tile {
            case .obstruction: []
            case .damaged: Set(shapes.map(\.sides))
            case .trace(let shape): [shape]
            }
        }
    }

    /// Sweeps the board until every shape fits some shape of each neighbour. Nil: a trace has none.
    private static func crossOut(_ start: Candidates, _ board: Board) -> Candidates? {
        var candidates = start
        var changed = true
        while changed {
            changed = false
            for tile in board.tiles.indices where board.tiles[tile] != .obstruction {
                let fitting = candidates[tile].filter { shape in
                    Sides.each.allSatisfy { side in
                        let neighbours = candidates[board.neighbour(of: tile, side)]
                        return shape.contains(side)
                            ? neighbours.contains { $0.contains(side.opposite) }
                            : neighbours.isEmpty || neighbours.contains { !$0.contains(side.opposite) }
                    }
                }
                if fitting.isEmpty { return nil }
                changed = changed || fitting.count < candidates[tile].count
                candidates[tile] = fitting
            }
        }
        return candidates
    }

    /// Every way to complete the board as one loop. Refuses a board that needs too many attempts.
    private static func loops(
        _ start: Candidates, _ board: Board, _ attempts: inout Int
    ) throws -> [Candidates] {
        attempts -= 1
        if attempts < 0 { throw AoCError.unsupported("too many shapes to try") }
        guard let candidates = crossOut(start, board) else { return [] }
        guard let tile = candidates.firstIndex(where: { $0.count > 1 }) else {
            return isSingleLoop(candidates, board) ? [candidates] : []
        }
        return try candidates[tile].flatMap { shape in
            var next = candidates
            next[tile] = [shape]
            return try loops(next, board, &attempts)
        }
    }

    /// Follows the traces from the first one and counts them.
    private static func isSingleLoop(_ candidates: Candidates, _ board: Board) -> Bool {
        guard let start = candidates.firstIndex(where: { !$0.isEmpty }) else { return false }
        var (tile, cameFrom, length) = (start, Sides(), 0)
        repeat {
            let shape = candidates[tile].first ?? []
            guard let side = Sides.each.first(where: { shape.contains($0) && $0 != cameFrom }) else {
                return false
            }
            tile = board.neighbour(of: tile, side)
            cameFrom = side.opposite
            length += 1
        } while tile != start
        return length == candidates.count { !$0.isEmpty }
    }

    // MARK: Shared

    enum Tile: Equatable {
        case obstruction
        case damaged
        case trace(Sides)
    }

    /// The sketch, row by row, with a border of obstructions, so that every trace has four neighbours.
    struct Board {
        let width: Int
        private(set) var tiles: [Tile]

        init(_ input: String) throws {
            let text = input.utf8
            let isLineBreak = { (byte: UInt8) in byte == UInt8(ascii: "\n") || byte == UInt8(ascii: "\r") }
            var rows: [Substring.UTF8View] = []
            if let first = text.firstIndex(where: { !isLineBreak($0) }),
                let last = text.lastIndex(where: { !isLineBreak($0) })
            {
                rows = text[first...last].split(
                    separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false
                )
                .map { $0.last == UInt8(ascii: "\r") ? $0.dropLast() : $0 }
            }

            width = (rows.first?.count ?? 0) + 2
            tiles = Array(repeating: .obstruction, count: width)
            for row in rows {
                guard row.count == width - 2 else { throw AoCError.malformed("rows of different lengths") }
                tiles.append(.obstruction)
                for byte in row { tiles.append(try Tile(byte)) }
                tiles.append(.obstruction)
            }
            tiles += Array(repeating: .obstruction, count: width)
        }

        /// Whether a chessboard laid over the board has as many black traces as white ones. Without that
        /// there is no single loop: each of its steps changes the colour and it ends where it started, so
        /// it visits the colours equally often, and it visits every trace once.
        var hasBalancedColours: Bool {
            var surplus = 0
            for (tile, content) in tiles.enumerated() where content != .obstruction {
                surplus += (tile / width + tile % width).isMultiple(of: 2) ? 1 : -1
            }
            return surplus == 0
        }

        func neighbour(of tile: Int, _ side: Sides) -> Int {
            switch side {
            case .up: tile - width
            case .down: tile + width
            case .left: tile - 1
            default: tile + 1
            }
        }

        /// The side of the first tile that borders on the second, if they are neighbours.
        func side(from tile: Int, to other: Int) -> Sides? {
            Sides.each.first { neighbour(of: tile, $0) == other }
        }

        /// The sum of base time × position factor over the tiles with a known shape.
        func printTime(shape: (Int) -> Sides?) -> Int {
            var total = 0
            for tile in tiles.indices {
                guard let sides = shape(tile), let time = shapes.first(where: { $0.sides == sides })?.time
                else {
                    continue
                }
                let (row, column) = (tile / width - 1, tile % width - 1)
                total += time * (1 + row + 1000 * column)
            }
            return total
        }
    }
}

extension Day09.Tile {
    init(_ symbol: UInt8) throws {
        switch symbol {
        case UInt8(ascii: "#"): self = .obstruction
        case UInt8(ascii: "."): self = .damaged
        default:
            guard let shape = Day09.shapes.first(where: { $0.symbol == Character(Unicode.Scalar(symbol)) })
            else {
                throw AoCError.malformed("not a tile: \(Unicode.Scalar(symbol))")
            }
            self = .trace(shape.sides)
        }
    }
}
