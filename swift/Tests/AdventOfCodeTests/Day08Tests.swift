import Testing

@testable import AdventOfCode

struct Day08Tests {
    let day = Day08.day
    let partOne = Day08.day.parts[0]
    let partTwo = Day08.day.parts[1]

    private func input(_ seed: String, _ start: Int, _ length: Int) -> String {
        "Seed: \(seed)\nPassword start: \(start)\nPassword length: \(length)\n"
    }

    @Test func examples() throws {
        let example = Data.example(day: 8)
        partOne.expect(example, "dceacbed")
        partTwo.expect(example, "edebcaac")
        // `expect` lets a naive version abstain; here it must not.
        #expect(try Day08.partOneNaive(example) == "dceacbed")
        #expect(try Day08.partTwoNaive(example) == "edebcaac")
    }

    @Test func passwordInsideTheSeed() {
        partOne.expect(input("abcde", 1, 5), "abcde")
        partOne.expect(input("abcde", 2, 3), "bcd")
        partOne.expect(input("aBCde", 5, 2), "ea")
    }

    @Test func everyLetterMatchesTheBuiltString() {
        for seed in ["a", "ab", "abc", "abcde", "abcdefghijklmnopqrstuvwxyz"].map({ Array($0.utf8) }) {
            let string = Day08.extend(seed, to: seed.count == 1 ? 2 : 5000)
            #expect((1...string.count).map { Day08.letter(at: $0, seed: seed) } == string)
        }
    }

    @Test func blockBoundariesFarAway() {
        // Four letters around the end of a step's block, at positions above the start part two adds.
        for step in [14_200_000, 15_000_000, 20_000_000] {
            let end = 7 + step * (step + 1) / 2
            partTwo.expectAgreement(input("abcdefg", end - 1 - Day08.secondStart, 4))
        }
    }

    @Test func oneLetterSeedStopsAtTwoLetters() {
        partOne.expect(input("a", 1, 2), "aa")
        partOne.expect(input("a", 2, 1), "a")
        for (start, length) in [(1, 3), (2, 2), (3, 1)] {
            partOne.expect(input("a", start, length), throws: .noAnswer)
        }
        partTwo.expect(input("a", 1, 1), throws: .noAnswer)
        partOne.expect(input("ab", 3, 3), "aab")
    }

    @Test func emptyPassword() {
        for (seed, start) in [("abcde", 60), ("a", 9), ("ab", Int.max)] {
            day.expect(input(seed, start, 0), "")
        }
    }

    @Test func anyOrderOfLinesAndWhitespace() {
        for text in [
            "Password length: 8\r\n\r\nSeed: abcde\r\nPassword start: 60\r\n",
            "\n\n  Password start:  60 \n\tSeed: abcde\nPassword length: 8",
        ] {
            partOne.expect(text, "dceacbed")
            partTwo.expect(text, "edebcaac")
        }
    }

    @Test func malformed() {
        let start = "Password start: 60"
        let length = "Password length: 8"
        for lines in [
            [], ["", ""], [start, length], ["Seed: abcde", length], ["Seed: abcde", start],
            ["Seed:", start, length], ["Seed: ab1", start, length], ["Seed: abč", start, length],
            ["Seed: ab cd", start, length], ["Seed: abcde", start, start, length],
            ["Seed: abcde", start, length, "Salt: x"], ["Seed: abcde", "Password begin: 60", length],
            ["Seed: abcde", "Password start: 0", length], ["Seed: abcde", "Password start: -1", length],
            ["Seed: abcde", start, "Password length: -1"], ["Seed: abcde", start, "Password length: x"],
            ["Seed: abcde", "Password start: 9223372036854775808", length],
        ] {
            day.expect(lines.joined(separator: "\n"), throws: .malformed(""))
        }
    }

    @Test func limits() throws {
        for (start, length) in [
            (Int.max, 1), (Int.max, Int.max), (1, Int.max), (1, Day08.maxLength + 1),
            (Day08.maxPosition, 2),
        ] {
            day.expect(input("abcde", start, length), throws: .overflow)
        }
        let second = Day08.maxPosition - Day08.secondStart
        partTwo.expect(input("abcde", second, 2), throws: .overflow)

        // The last supported position, which both parts reach.
        #expect(
            try Day08.partOne(input("abcde", Day08.maxPosition, 1))
                == Day08.partTwo(input("abcde", second, 1)))
        #expect(try Day08.partOne(input("ab", 1, Day08.maxLength)).utf8.count == Day08.maxLength)
    }

    @Test func naiveVersionsRefuseHugeWork() {
        #expect(partOne.naive?.outcome(input("abcde", 1_000_000_000_000, 8)) == .unsupported)
        #expect(partTwo.naive?.outcome(input("abcde", 60, 1000)) == .unsupported)
        #expect(partTwo.naive?.outcome(input("abcde", 1 << 59, 8)) == .unsupported)
    }

    @Test func versionsAgreeOnRandomInputs() {
        var random = SeededGenerator(seed: 8)
        func randomInput(start: ClosedRange<Int>, length: ClosedRange<Int>) -> String {
            let seed = (0..<Int.random(in: 1...9, using: &random)).map { _ in
                Character(UnicodeScalar(UInt8.random(in: 97...122, using: &random)))
            }
            return input(
                String(seed), Int.random(in: start, using: &random), Int.random(in: length, using: &random))
        }
        for _ in 0..<500 { partOne.expectAgreement(randomInput(start: 1...3000, length: 0...40)) }
        // Each letter costs the naive version some milliseconds.
        for _ in 0..<30 { partTwo.expectAgreement(randomInput(start: 1...1_000_000_000_000, length: 0...3)) }
    }
}
