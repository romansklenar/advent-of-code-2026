import Testing

@testable import AdventOfCode

/// Every version of every part gives the accepted answer on the real input. Skipped when the
/// inputs are missing (CI).
@Test(.enabled(if: Data.input(day: 1) != nil), arguments: allDays.map(\.number))
func acceptedAnswers(day number: Int) throws {
    let day = allDays[number - 1]
    let input = try #require(Data.input(day: number))
    #expect(day.parts.count == (number == 12 ? 1 : 2))
    for (index, part) in day.parts.enumerated() {
        let accepted = try #require(Data.acceptedAnswer(day: number, part: index + 1))
        for (name, outcome) in part.outcomes(input) {
            #expect(outcome == .answer(accepted), "part \(index + 1) \(name)")
        }
    }
}

@Test func checkedArithmeticThrowsInsteadOfTrapping() {
    #expect(throws: AoCError.overflow) { try Int.max.adding(1) }
    #expect(throws: AoCError.overflow) { try Int.min.subtracting(1) }
    #expect(throws: AoCError.overflow) { try Int.min.multiplied(by: -1) }
    #expect((try? Int.max.adding(-1)) == Int.max - 1)
}
