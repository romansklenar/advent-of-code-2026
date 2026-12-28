import Testing

@testable import AdventOfCode

/// The assertions every day's tests share. Each runs every version of a part; a naive version that
/// refuses an input as unsupported abstains.
extension Part {
    /// Every version answers `answer`.
    func expect(
        _ input: String, _ answer: some CustomStringConvertible,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        expect(input, .answer(answer.description), sourceLocation)
    }

    /// Every version fails with an error of the same kind as `error`.
    func expect(_ input: String, throws error: AoCError, sourceLocation: SourceLocation = #_sourceLocation) {
        expect(input, .failure(error.kind), sourceLocation)
    }

    /// Every version gives the same answer or the same kind of error. The naive version may abstain only
    /// where the others refuse the input too: otherwise nothing would be compared.
    func expectAgreement(_ input: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let outcomes = outcomes(input)
        #expect(
            outcomes.count == versions.count || outcomes[0].outcome == .unsupported,
            "the naive version refused \(input.prefix(60).debugDescription)", sourceLocation: sourceLocation)
        expect(input, outcomes[0].outcome, sourceLocation)
    }

    private func expect(_ input: String, _ wanted: Outcome, _ sourceLocation: SourceLocation) {
        for (name, outcome) in outcomes(input) {
            #expect(
                outcome == wanted, "\(name) on \(input.prefix(60).debugDescription)",
                sourceLocation: sourceLocation)
        }
    }
}

/// The same checks for both parts at once.
extension Day {
    func expect(
        _ input: String, _ answer: some CustomStringConvertible,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        for part in parts { part.expect(input, answer, sourceLocation: sourceLocation) }
    }

    func expect(_ input: String, throws error: AoCError, sourceLocation: SourceLocation = #_sourceLocation) {
        for part in parts { part.expect(input, throws: error, sourceLocation: sourceLocation) }
    }

    func expectAgreement(_ input: String, sourceLocation: SourceLocation = #_sourceLocation) {
        for part in parts { part.expectAgreement(input, sourceLocation: sourceLocation) }
    }
}

/// A small seeded generator (SplitMix64), so that random tests repeat.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
