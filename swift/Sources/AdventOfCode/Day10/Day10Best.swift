/// The reference's A* with a flat array for the fewest broadcasts per state, where that array is small
/// enough, and with moves that are already packed, so that no state is unpacked into an Array of tiles.
extension Day10 {
    static func partTwoBest(_ input: String) throws -> Int {
        try productOverRegions(input) { try fewestBroadcastsBest(compartments(of: $0)) }
    }

    static func fewestBroadcastsBest(_ robots: [Compartment], stateLimit: Int = stateLimit) throws -> Int {
        guard robots.allSatisfy({ $0.nearestShelter != nil }) else { throw AoCError.noAnswer }
        let compartments = robots + [.sheltered]
        let packing = try Packing(compartments)
        let fields = zip(packing.fields, compartments).map { Field(shift: $0.shift, mask: $0.mask, $1) }
        let estimates = pairEstimates(compartments)
        func estimate(_ state: UInt64) -> Int {
            var highest = 0
            for pair in estimates.indices {
                let first = fields[estimates[pair].first].tile(in: state)
                let second = fields[estimates[pair].second].tile(in: state)
                highest = max(highest, estimates[pair].distances[first * estimates[pair].secondSize + second])
            }
            return highest
        }

        // Every robot starts on tile 0.
        var total = estimate(0)
        guard total < unreachable else { throw AoCError.noAnswer }
        var open: [[(state: UInt64, made: Int)]] = Array(repeating: [], count: total + 1)
        open[total].append((0, 0))
        var fewest = Fewest(stateWidth: packing.width, limit: stateLimit)
        _ = try fewest.lower(0, to: 0)
        while total < open.count {
            guard let (state, made) = open[total].popLast() else {
                total += 1
                continue
            }
            if made == total { return made }
            if fewest[state] < made { continue }
            for direction in 0..<4 {
                var next: UInt64 = 0
                for robot in fields.indices {
                    next |= fields[robot].moves[4 * fields[robot].tile(in: state) + direction]
                }
                guard try fewest.lower(next, to: made + 1) else { continue }
                let remaining = estimate(next)
                if remaining == unreachable { continue }
                let nextTotal = made + 1 + remaining
                while open.count <= nextTotal { open.append([]) }
                open[nextTotal].append((next, made + 1))
            }
        }
        throw AoCError.noAnswer
    }

    /// One robot's part of a packed state.
    private struct Field {
        let shift: Int
        let mask: UInt64
        /// `moves[4 * tile + direction]`: the tile the move ends on, shifted into place.
        let moves: [UInt64]

        init(shift: Int, mask: UInt64, _ compartment: Compartment) {
            self.shift = shift
            self.mask = mask
            moves = compartment.moves.map { UInt64($0) << shift }
        }

        func tile(in state: UInt64) -> Int { Int(state >> shift & mask) }
    }

    /// The fewest broadcasts found so far that lead to a state.
    private struct Fewest {
        /// By state, for states of at most 22 bits (16 MB); empty for wider ones.
        private var flat: [Int32] = []
        private var byState: [UInt64: Int32] = [:]
        /// How many states `byState` may hold.
        private let limit: Int

        init(stateWidth: Int, limit: Int) {
            self.limit = limit
            if stateWidth <= 22 { flat = Array(repeating: .max, count: 1 << stateWidth) }
        }

        subscript(state: UInt64) -> Int { Int(flat.isEmpty ? byState[state] ?? .max : flat[Int(state)]) }

        /// Returns whether `made` is fewer than known.
        mutating func lower(_ state: UInt64, to made: Int) throws -> Bool {
            guard made < self[state] else { return false }
            if flat.isEmpty {
                guard byState.count < limit else {
                    throw AoCError.unsupported("too many joint positions")
                }
                byState[state] = Int32(made)
            } else {
                flat[Int(state)] = Int32(made)
            }
            return true
        }
    }
}
