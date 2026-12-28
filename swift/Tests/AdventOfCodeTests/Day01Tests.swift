import Testing

@testable import AdventOfCode

struct Day01Tests {
    let day = Day01.day
    let partOne = Day01.day.parts[0]
    let partTwo = Day01.day.parts[1]

    @Test func examples() {
        let example = Data.example(day: 1)
        partOne.expect(example, 186276)
        partTwo.expect(example, 193050)
    }

    @Test func tiesGoToTheSmallerID() {
        day.expect("7\n5\n3\n2", 2 * 3 * 5)
        // A tie only for the third place.
        partOne.expect("11 11 11 7 7 5 3", 11 * 7 * 3)
        partTwo.expect("11 11 11 7 7 5 5 3", 3 * 5 * 7)
        partTwo.expect("11 11 7 7 5 3", 3 * 5 * 7)
    }

    @Test func fewerThanThreeDistinctIDsHaveNoAnswer() {
        for input in ["", "\n\n", "7", "7\n7\n7\n5"] {
            day.expect(input, throws: .noAnswer)
        }
    }

    @Test func anyWhitespaceSeparatesIDs() {
        for input in ["\n2\n3\n5\n\n", "2\r\n3\r\n5\r\n", "  2 3\t5"] {
            day.expect(input, 30)
        }
    }

    @Test func signedIDs() {
        day.expect("-2\n+3\n5", -30)
    }

    @Test func malformedIDs() {
        for word in ["x", "1.5", "7x", "-", "٣", "9223372036854775808"] {
            day.expect("2\n3\n5\n\(word)", throws: .malformed(""))
        }
    }

    @Test func overflow() {
        day.expect("3000000\n3000001\n3000002", throws: .overflow)
        partOne.expect("1\n2\n\(Int.max / 2)", Int.max - 1)
        // Multiplied in rank order: 0 hides the overflow only when it ranks before the huge IDs.
        let zeroIsRarest = "4000000000 4000000000 4000000001 4000000001 0"
        partOne.expect(zeroIsRarest, throws: .overflow)
        partTwo.expect(zeroIsRarest, 0)
    }

    @Test func versionsAgreeOnRandomInputs() {
        var random = SeededGenerator(seed: 1)
        for _ in 0..<500 {
            // Few different IDs, so that ties and lists with fewer than three IDs are common.
            let ids = (0..<Int.random(in: 0...30, using: &random)).map { _ in
                Int.random(in: -3...9, using: &random)
            }
            let input = ids.map(String.init).joined(separator: "\n")
            day.expectAgreement(input)
        }
    }
}
