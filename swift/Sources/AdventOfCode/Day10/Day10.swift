enum Day10 {
    static let day = Day(
        10,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo, best: partTwoBest),
        ])

    // MARK: Reference, part one: robots never meet, so each takes its shortest way

    static func partOne(_ input: String) throws -> Int {
        try productOverRegions(input) { region in
            try compartments(of: region).reduce(0) { total, compartment in
                guard let distance = compartment.nearestShelter else { throw AoCError.noAnswer }
                return total + distance
            }
        }
    }

    // MARK: Reference, part two: A* over the joint positions

    static func partTwo(_ input: String) throws -> Int {
        try productOverRegions(input) { try fewestBroadcasts(compartments(of: $0)) }
    }

    /// Keeps the reference below about 1.1 GB.
    static let stateLimit = 1 << 24

    /// The limit is a parameter only for the tests.
    static func fewestBroadcasts(_ robots: [Compartment], stateLimit: Int = stateLimit) throws -> Int {
        guard robots.allSatisfy({ $0.nearestShelter != nil }) else { throw AoCError.noAnswer }
        // The extra robot never moves and is always sheltered: its pairs are the robots on their own.
        let compartments = robots + [.sheltered]
        let packing = try Packing(compartments)
        let estimates = pairEstimates(compartments)
        func estimate(_ tiles: [Int]) -> Int { estimates.reduce(0) { max($0, $1[tiles]) } }

        var tiles = Array(repeating: 0, count: compartments.count)
        var next = tiles
        let start = packing.pack(tiles)
        var total = estimate(tiles)
        guard total < unreachable else { throw AoCError.noAnswer }

        // `open[total]` holds the states with that sum of broadcasts made and estimated. The newest
        // goes first: it is deeper, so the last total is not searched in full.
        var open: [[(state: UInt64, made: Int)]] = Array(repeating: [], count: total + 1)
        open[total].append((start, 0))
        var fewest = [start: 0]
        while total < open.count {
            guard let (state, made) = open[total].popLast() else {
                total += 1
                continue
            }
            // The estimate is 0 only when every robot is on a shelter.
            if made == total { return made }
            if fewest[state]! < made { continue }
            packing.unpack(state, into: &tiles)
            for direction in 0..<4 {
                for robot in tiles.indices {
                    next[robot] = compartments[robot].moves[4 * tiles[robot] + direction]
                }
                let nextState = packing.pack(next)
                if let known = fewest[nextState], known <= made + 1 { continue }
                guard fewest.count < stateLimit else {
                    throw AoCError.unsupported("too many joint positions")
                }
                fewest[nextState] = made + 1
                let remaining = estimate(next)
                if remaining == unreachable { continue }
                let nextTotal = made + 1 + remaining
                while open.count <= nextTotal { open.append([]) }
                open[nextTotal].append((nextState, made + 1))
            }
        }
        throw AoCError.noAnswer
    }

    /// Puts the robots' tiles into the bit fields of one integer.
    struct Packing {
        private(set) var fields: [(shift: Int, mask: UInt64)] = []
        /// In bits.
        private(set) var width = 0

        init(_ compartments: [Compartment]) throws {
            for compartment in compartments {
                let bits = Int.bitWidth - (compartment.size - 1).leadingZeroBitCount
                fields.append((width, 1 << bits - 1))
                width += bits
            }
            guard width <= UInt64.bitWidth else { throw AoCError.unsupported("joint positions over 64 bits") }
        }

        func pack(_ tiles: [Int]) -> UInt64 {
            var state: UInt64 = 0
            for (robot, field) in fields.enumerated() { state |= UInt64(tiles[robot]) << field.shift }
            return state
        }

        func unpack(_ state: UInt64, into tiles: inout [Int]) {
            for (robot, field) in fields.enumerated() {
                tiles[robot] = Int(state >> field.shift & field.mask)
            }
        }
    }

    /// The fewest broadcasts that shelter two robots at once, whatever the others do. The region
    /// never needs fewer, and one broadcast lowers it by at most one, as A* requires.
    struct PairEstimate {
        let first: Int
        let second: Int
        let secondSize: Int
        /// Indexed by first tile * secondSize + second tile.
        let distances: [Int]

        subscript(tiles: [Int]) -> Int { distances[tiles[first] * secondSize + tiles[second]] }
    }

    static let unreachable = Int.max

    /// A larger table costs more to build than it saves.
    private static let pairLimit = 4096

    /// For every pair within `pairLimit`, and for every robot paired with the last, which never moves.
    static func pairEstimates(_ compartments: [Compartment]) -> [PairEstimate] {
        let sources = compartments.map(\.sources)
        var estimates: [PairEstimate] = []
        for second in compartments.indices {
            let isLast = second == compartments.count - 1
            for first in 0..<second
            where isLast || compartments[first].size * compartments[second].size <= pairLimit {
                estimates.append(
                    PairEstimate(
                        first: first, second: second, secondSize: compartments[second].size,
                        distances: jointDistances(
                            compartments[first], sources[first], compartments[second], sources[second])))
            }
        }
        return estimates
    }

    /// Breadth-first search backwards from every pair of shelters.
    private static func jointDistances(
        _ a: Compartment, _ sourcesA: [[Int]], _ b: Compartment, _ sourcesB: [[Int]]
    ) -> [Int] {
        var distances = Array(repeating: unreachable, count: a.size * b.size)
        var queue: [Int] = []
        for tileA in 0..<a.size where a.isShelter[tileA] {
            for tileB in 0..<b.size where b.isShelter[tileB] {
                distances[tileA * b.size + tileB] = 0
                queue.append(tileA * b.size + tileB)
            }
        }
        var head = 0
        while head < queue.count {
            let pair = queue[head]
            head += 1
            let (tileA, tileB) = pair.quotientAndRemainder(dividingBy: b.size)
            for direction in 0..<4 {
                for sourceA in sourcesA[4 * tileA + direction] {
                    for sourceB in sourcesB[4 * tileB + direction] {
                        let source = sourceA * b.size + sourceB
                        if distances[source] < unreachable { continue }
                        distances[source] = distances[pair] + 1
                        queue.append(source)
                    }
                }
            }
        }
        return distances
    }

    // MARK: Naive: breadth-first search over the positions of all robots together

    static func partOneNaive(_ input: String) throws -> Int {
        try productOverRegions(input) { region in
            try jointSearch(region) { robots, moved in
                robots.indices.map { robot in
                    var one = robots
                    one[robot] = moved[robot]
                    return one
                }
            }
        }
    }

    static func partTwoNaive(_ input: String) throws -> Int {
        try productOverRegions(input) { try jointSearch($0) { _, moved in [moved] } }
    }

    /// Enough for every region of the example; the real input is far beyond any joint search.
    private static let naiveLimit = 1 << 17

    /// `outcomes` gives the positions one instruction can lead to, from the robots' positions and from
    /// where that direction would take each of them.
    private static func jointSearch(
        _ region: Region, outcomes: (_ robots: [Position], _ moved: [Position]) -> [[Position]]
    ) throws -> Int {
        var jointPositions = 1
        for compartment in try compartments(of: region) {
            // At least 2: many one-tile compartments cost memory too.
            jointPositions = try jointPositions.multiplied(by: max(compartment.size, 2))
            guard jointPositions <= naiveLimit else { throw AoCError.unsupported("too many joint positions") }
        }
        let start = region.robots
        var seen: Set = [start]
        var frontier = [start]
        var steps = 0
        while !frontier.isEmpty {
            if frontier.contains(where: { $0.allSatisfy { region[$0] == Tile.shelter } }) { return steps }
            var next: [[Position]] = []
            for robots in frontier {
                for direction in 0..<4 {
                    let moved = robots.map { region.move($0, direction) }
                    for outcome in outcomes(robots, moved) where seen.insert(outcome).inserted {
                        next.append(outcome)
                    }
                }
            }
            frontier = next
            steps += 1
        }
        throw AoCError.noAnswer
    }

    // MARK: Compartments

    /// The tiles one robot can reach, numbered in breadth-first order from its starting tile, 0.
    struct Compartment {
        /// `moves[4 * tile + direction]`: where the move ends, the tile itself when crystals block it.
        var moves: [Int] = []
        var isShelter: [Bool] = []
        /// Moves from the start, nil without a shelter.
        var nearestShelter: Int?

        var size: Int { isShelter.count }

        /// A single tile, a shelter.
        static let sheltered = Compartment(moves: [0, 0, 0, 0], isShelter: [true], nearestShelter: 0)

        /// `sources[4 * tile + direction]`: the tiles from which that move ends on `tile`.
        var sources: [[Int]] {
            var sources: [[Int]] = Array(repeating: [], count: 4 * size)
            for tile in 0..<size {
                for direction in 0..<4 { sources[4 * moves[4 * tile + direction] + direction].append(tile) }
            }
            return sources
        }
    }

    /// One per robot. Two robots in one compartment could block each other, which the puzzle does not
    /// define for a broadcast: every port refuses them, in both parts.
    static func compartments(of region: Region) throws -> [Compartment] {
        var numbers = region.rows.map { Array(repeating: -1, count: $0.count) }
        return try region.robots.map { robot in
            guard numbers[robot.row][robot.column] < 0 else {
                throw AoCError.unsupported("two robots in one compartment")
            }
            numbers[robot.row][robot.column] = 0
            var compartment = Compartment()
            var tiles = [(position: robot, distance: 0)]
            var head = 0
            while head < tiles.count {
                let (position, distance) = tiles[head]
                head += 1
                let isShelter = region[position] == Tile.shelter
                if isShelter && compartment.nearestShelter == nil { compartment.nearestShelter = distance }
                for direction in 0..<4 {
                    let target = region.move(position, direction)
                    if numbers[target.row][target.column] < 0 {
                        numbers[target.row][target.column] = tiles.count
                        tiles.append((target, distance + 1))
                    }
                    compartment.moves.append(numbers[target.row][target.column])
                }
                compartment.isShelter.append(isShelter)
            }
            return compartment
        }
    }

    // MARK: Input

    enum Tile {
        static let path = UInt8(ascii: ".")
        static let crystal = UInt8(ascii: "#")
        static let robot = UInt8(ascii: "@")
        static let shelter = UInt8(ascii: "S")
    }

    struct Position: Hashable {
        var row: Int
        var column: Int
    }

    struct Region {
        /// May differ in length: everything outside them counts as crystal.
        let rows: [[UInt8]]
        let robots: [Position]

        init(_ rows: [[UInt8]]) throws {
            var robots: [Position] = []
            for (row, tiles) in rows.enumerated() {
                for (column, tile) in tiles.enumerated() {
                    switch tile {
                    case Tile.robot: robots.append(Position(row: row, column: column))
                    case Tile.path, Tile.crystal, Tile.shelter: break
                    default: throw AoCError.malformed("not a tile: \(Unicode.Scalar(tile))")
                    }
                }
            }
            self.rows = rows
            self.robots = robots
        }

        subscript(position: Position) -> UInt8 {
            guard rows.indices.contains(position.row), rows[position.row].indices.contains(position.column)
            else { return Tile.crystal }
            return rows[position.row][position.column]
        }

        /// Directions 0 to 3: up, down, left, right.
        func move(_ position: Position, _ direction: Int) -> Position {
            var target = position
            switch direction {
            case 0: target.row -= 1
            case 1: target.row += 1
            case 2: target.column -= 1
            default: target.column += 1
            }
            return self[target] == Tile.crystal ? position : target
        }
    }

    static func productOverRegions(
        _ input: String, _ fewestInstructions: (Region) throws -> Int
    ) throws -> Int {
        let regions = try parse(input)
        guard !regions.isEmpty else { throw AoCError.noAnswer }
        return try regions.reduce(1) { try $0.multiplied(by: fewestInstructions($1)) }
    }

    private static func parse(_ input: String) throws -> [Region] {
        let lines = input.utf8.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
            .map { $0.last == UInt8(ascii: "\r") ? $0.dropLast() : $0 }
        return try lines.split(whereSeparator: \.isEmpty).map { try Region($0.map(Array.init)) }
    }
}
