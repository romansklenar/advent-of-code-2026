enum Day06 {
    static let day = Day(
        6,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ])

    struct Point: Hashable {
        var x, y: Int

        static func + (a: Point, b: Point) throws -> Point {
            try Point(x: a.x.adding(b.x), y: a.y.adding(b.y))
        }
        static func - (a: Point, b: Point) throws -> Point {
            try Point(x: a.x.subtracting(b.x), y: a.y.subtracting(b.y))
        }

        func isNextTo(_ other: Point) -> Bool { abs(x - other.x) + abs(y - other.y) == 1 }
    }

    /// The point where a light must end up.
    typealias Anchor = (id: Int, point: Point)

    static let anchors: [Anchor] = [
        (1, Point(x: 47, y: 30)), (2, Point(x: 29, y: 59)), (3, Point(x: 56, y: 35)),
    ]
    static let wantedID = 2026

    static let notAGrid = AoCError.malformed("the wires do not form a square grid")

    // MARK: Reference: lay out the grid row by row

    static func partOne(_ input: String) throws -> Int { try layOut(input).middle() }

    static func partTwo(_ input: String) throws -> String {
        try layOut(input).locate(wantedID, anchors: anchors)
    }

    /// Takes the first light that fits without asking whether it is the only one. In a grid it is;
    /// `Grid.init` refuses everything else.
    static func layOut(_ input: String) throws -> Grid {
        let wiring = try Wiring(input)
        let neighbours = wiring.neighbours
        guard let corner = neighbours.firstIndex(where: { $0.count == 2 }) else { throw notAGrid }

        var placed = [corner]
        var isPlaced = neighbours.map { _ in false }
        isPlaced[corner] = true
        func placeNeighbour(of light: Int, maxWires: Int) throws -> Int {
            let next = neighbours[light].first { !isPlaced[$0] && neighbours[$0].count <= maxWires }
            guard let next else { throw notAGrid }
            isPlaced[next] = true
            placed.append(next)
            return next
        }

        // The top row runs along the edge, where no light has four wires, to the next corner.
        var light = corner
        repeat {
            light = try placeNeighbour(of: light, maxWires: 3)
        } while neighbours[light].count > 2

        // Below it, the only neighbour left of the light above is the one underneath.
        let side = placed.count
        while placed.count < neighbours.count {
            _ = try placeNeighbour(of: placed[placed.count - side], maxWires: 4)
        }

        var points = neighbours.map { _ in Point(x: 0, y: 0) }
        for (cell, light) in placed.enumerated() { points[light] = Point(x: cell % side, y: cell / side) }
        return try Grid(wiring, points: points, side: side)
    }

    // MARK: Naive: coordinates from the distances to three corners

    static func partOneNaive(_ input: String) throws -> Int { try layOutNaive(input).middle() }

    static func partTwoNaive(_ input: String) throws -> String {
        try layOutNaive(input).locate(wantedID, anchors: anchors)
    }

    /// With the corners at the left and right end of the top row, a light's distances to them are
    /// x + y and (side - 1 - x) + y; their difference gives x. The corner below gives y.
    static func layOutNaive(_ input: String) throws -> Grid {
        let wiring = try Wiring(input)
        let corners = wiring.neighbours.indices.filter { wiring.neighbours[$0].count == 2 }
        guard corners.count == 4 else { throw notAGrid }

        let fromFirst = wiring.distances(from: corners[0])
        let others = corners.dropFirst().sorted { fromFirst[$0] < fromFirst[$1] }
        let fromRight = wiring.distances(from: others[0])
        let fromBelow = wiring.distances(from: others[1])
        let last = fromFirst[others[0]]

        let points = wiring.ids.indices.map { light in
            Point(
                x: (fromFirst[light] - fromRight[light] + last) / 2,
                y: (fromFirst[light] - fromBelow[light] + last) / 2)
        }
        return try Grid(wiring, points: points, side: last + 1)
    }

    // MARK: Shared

    /// Which lights are wired together. Lights are numbered in order of appearance, so that only the
    /// parser looks up IDs in a Dictionary.
    struct Wiring {
        private(set) var ids: [Int] = []
        private(set) var neighbours: [[Int]] = []

        init(_ input: String) throws {
            var numbers: [Int: Int] = [:]
            func light(_ word: Substring) throws -> Int {
                guard let id = Int(word) else { throw AoCError.malformed("not a light: \(word)") }
                if let known = numbers[id] { return known }
                let new = ids.count
                numbers[id] = new
                ids.append(id)
                neighbours.append([])
                return new
            }

            for line in input.words {
                let ends = line.utf8.split(separator: UInt8(ascii: "-"), omittingEmptySubsequences: false)
                guard ends.count == 2 else {
                    throw AoCError.malformed("not a list of wires: \(line)")
                }
                let from = try light(Substring(ends[0]))
                for word in ends[1].split(separator: UInt8(ascii: ","), omittingEmptySubsequences: false) {
                    try connect(from, light(Substring(word)))
                }
            }
            if ids.isEmpty { throw AoCError.noAnswer }
        }

        /// A wire listed twice, or from both ends, counts once.
        private mutating func connect(_ a: Int, _ b: Int) throws {
            if neighbours[a].contains(b) { return }
            guard a != b, neighbours[a].count < 4, neighbours[b].count < 4 else { throw notAGrid }
            neighbours[a].append(b)
            neighbours[b].append(a)
        }

        /// The number of wires to each light from `start` (breadth-first), -1 where none lead.
        func distances(from start: Int) -> [Int] {
            var distances = ids.map { _ in -1 }
            distances[start] = 0
            var queue = [start]
            var head = 0
            while head < queue.count {
                let light = queue[head]
                head += 1
                for next in neighbours[light] where distances[next] < 0 {
                    distances[next] = distances[light] + 1
                    queue.append(next)
                }
            }
            return distances
        }
    }

    /// The lights at their points of a square, checked: the wires join exactly the adjacent ones.
    struct Grid {
        let ids: [Int]
        let points: [Point]
        let side: Int

        /// side² lights on different points inside the square, 2 · side · (side - 1) wires and each
        /// of them between adjacent points: then no wire is missing and none is extra.
        init(_ wiring: Wiring, points: [Point], side: Int) throws {
            guard side * side == points.count else { throw notAGrid }
            var isTaken = points.map { _ in false }
            var wireEnds = 0
            for (point, neighbours) in zip(points, wiring.neighbours) {
                guard 0..<side ~= point.x, 0..<side ~= point.y, !isTaken[point.y * side + point.x],
                    neighbours.allSatisfy({ point.isNextTo(points[$0]) })
                else { throw notAGrid }
                isTaken[point.y * side + point.x] = true
                wireEnds += neighbours.count
            }
            guard wireEnds == 4 * side * (side - 1) else { throw notAGrid }
            (self.ids, self.points, self.side) = (wiring.ids, points, side)
        }

        func middle() throws -> Int {
            let middle = Point(x: side / 2, y: side / 2)
            guard side % 2 == 1, let light = points.firstIndex(of: middle) else { throw AoCError.noAnswer }
            return ids[light]
        }

        /// The point `x,y` of the light `wanted` once the grid is turned, flipped and shifted so that
        /// every anchor is at its point. Several ways to do it must agree.
        func locate(_ wanted: Int, anchors: [Anchor]) throws -> String {
            var spots = try (anchors.map(\.id) + [wanted]).map { id in
                guard let light = ids.firstIndex(of: id) else { throw AoCError.noAnswer }
                return points[light]
            }
            var found: Set<Point> = []
            for _ in 0..<2 {
                for _ in 0..<4 {
                    spots = spots.map { Point(x: -$0.y, y: $0.x) }  // a quarter turn
                    let shift = try anchors[0].point - spots[0]
                    if try zip(anchors, spots).allSatisfy({ try $0.point == $1 + shift }) {
                        try found.insert(spots[anchors.count] + shift)
                    }
                }
                spots = spots.map { Point(x: -$0.x, y: $0.y) }  // a flip
            }
            guard found.count == 1, let point = found.first else { throw AoCError.noAnswer }
            return "\(point.x),\(point.y)"
        }
    }
}
