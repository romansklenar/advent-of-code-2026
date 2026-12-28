enum Day01 {
    static let day = Day(
        1,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ])

    /// How many containers carry an ID.
    typealias Tally = (count: Int, id: Int)

    /// Whether the first tally ranks before the second. The IDs differ, so with ties broken by the
    /// smaller ID the order is total and the Dictionary's iteration order cannot show.
    typealias Ranking = (Tally, Tally) -> Bool

    static func mostCommon(_ a: Tally, _ b: Tally) -> Bool { (b.count, a.id) < (a.count, b.id) }
    static func leastCommon(_ a: Tally, _ b: Tally) -> Bool { (a.count, a.id) < (b.count, b.id) }

    // MARK: Reference: count in a Dictionary, keep the best three in one pass

    static func partOne(_ input: String) throws -> Int { try product(of: firstThree(input, by: mostCommon)) }
    static func partTwo(_ input: String) throws -> Int { try product(of: firstThree(input, by: leastCommon)) }

    private static func firstThree(_ input: String, by precedes: Ranking) throws -> [Tally] {
        var counts: [Int: Int] = [:]
        for id in try parse(input) { counts[id, default: 0] += 1 }

        var best: [Tally] = []
        for (id, count) in counts {
            let tally = (count, id)
            best.insert(tally, at: best.firstIndex { precedes(tally, $0) } ?? best.endIndex)
            if best.count > 3 { best.removeLast() }
        }
        return best
    }

    // MARK: Naive: count each distinct ID by a scan of the whole list, then sort them all

    static func partOneNaive(_ input: String) throws -> Int {
        try product(of: firstThreeNaive(input, by: mostCommon))
    }

    static func partTwoNaive(_ input: String) throws -> Int {
        try product(of: firstThreeNaive(input, by: leastCommon))
    }

    private static func firstThreeNaive(_ input: String, by precedes: Ranking) throws -> [Tally] {
        let ids = try parse(input)
        let tallies = Set(ids).map { id in (count: ids.count { $0 == id }, id: id) }
        return Array(tallies.sorted(by: precedes).prefix(3))
    }

    // MARK: Shared

    private static func parse(_ input: String) throws -> [Int] {
        try input.words.map { word in
            guard let id = Int(word) else { throw AoCError.malformed("not an ID: \(word)") }
            return id
        }
    }

    private static func product(of tallies: [Tally]) throws -> Int {
        guard tallies.count == 3 else { throw AoCError.noAnswer }
        return try tallies.reduce(1) { try $0.multiplied(by: $1.id) }
    }
}
