import Testing

@testable import AdventOfCode

struct Day07Tests {
    let partOne = Day07.day.parts[0]
    let partTwo = Day07.day.parts[1]

    @Test func examples() {
        partOne.expect(Data.example(day: 7), "10185,13797")
        partTwo.expect(Data.example(day: 7), throws: .noAnswer)
        partOne.expect(Data.example(day: 7, 2), "9,5")
        partTwo.expect(Data.example(day: 7, 2), "10,7")
    }

    @Test func statementsAreReadBackwards() {
        partOne.expect("A is at 5,5\nA is +2,-1 from SHOVEL", "3,6")
        partOne.expect("M is at 1,2\nA is at 0,0\nM is between SHOVEL and A", "2,4")
    }

    @Test func cyclesNeedElimination() {
        // SHOVEL and P are at one and two thirds of the way from A to B.
        let cycle = "SHOVEL is between A and P\nP is between SHOVEL and B\nA is at 0,0\n"
        partOne.expect(cycle + "B is at 3,-6", "1,-2")
        partOne.expect(cycle + "B is at 3,-5", throws: .noAnswer)
        partOne.expect(cycle, throws: .noAnswer)
    }

    @Test func halvesAreExactOnTheWay() {
        partOne.expect("A is at 0,0\nB is at 1,0\nSHOVEL is between A and B", throws: .noAnswer)
        partOne.expect("A is at 0,0\nB is at 0,1\nSHOVEL is between A and B", throws: .noAnswer)
        partOne.expect("A is at 0,0\nB is at 1,3\nM is between A and B\nM is between A and SHOVEL", "1,3")
    }

    @Test func undeterminedTargetsHaveNoAnswer() {
        for input in [
            "", "\n\n", "A is at 1,2", "SHOVEL is +1,+1 from A", "A is between SHOVEL and B\nA is at 0,0",
            "SHOVEL is +0,+0 from SHOVEL", "SHOVEL is between SHOVEL and SHOVEL",
        ] {
            partOne.expect(input, throws: .noAnswer)
        }
    }

    @Test func oneLineMayRepeatALocation() {
        partOne.expect("A is at 4,2\nSHOVEL is between SHOVEL and A", "4,2")
        partOne.expect("A is at 4,2\nSHOVEL is between A and A", "4,2")
        partOne.expect("A is at 4,2\nA is between SHOVEL and SHOVEL", "4,2")
        partOne.expect("SHOVEL is at 1,1\nSHOVEL is +0,+1 from SHOVEL", throws: .malformed(""))
    }

    @Test func repeatedLocationsMustAgree() {
        let input = "SHOVEL is at 1,2\nA is at 0,0\nSHOVEL is +1,+2 from A\n"
        partOne.expect(input, "1,2")
        partOne.expect(input + "SHOVEL is at 1,3", throws: .malformed(""))
        partOne.expect(input + "SHOVEL is at 0,2", throws: .malformed(""))
        // A contradiction far from the target counts too, even when the target is missing.
        partOne.expect(input + "B is +1,+1 from C\nC is +1,+1 from B", throws: .malformed(""))
        partTwo.expect("B is +1,+1 from C\nC is +1,+1 from B", throws: .malformed(""))
        // A midpoint between grid points is a position like any other.
        partOne.expect(
            "A is at 0,0\nB is at 1,0\nSHOVEL is between A and B\nSHOVEL is at 7,7", throws: .malformed(""))
    }

    @Test func whitespaceAndSigns() {
        partOne.expect("\r\n A  is at -1,+2\r\n\r\nSHOVEL\tis 3,-4 from A \r\n", "2,-2")
    }

    @Test func malformedLines() {
        for line in [
            "A", "A is", "A is at", "A is at 1", "A is at 1,", "A is at ,1", "A is at 1,2,3", "A is at 1, 2",
            "A is at 1.5,2", "A is at x,2", "A is at 9223372036854775808,0", "A at is 1,2", "a is at 1,2",
            "É is at 1,2", "A is 1,2 from", "A is 1,2 of B", "A is 1,2 from b", "A is between B",
            "A is between B or C", "A is between B and C and D", "A is between B and 1,2",
        ] {
            partOne.expect("SHOVEL is at 1,2\n" + line, throws: .malformed(""))
        }
    }

    @Test func coordinatesAtTheEndsOfInt() {
        partOne.expect("SHOVEL is at \(Int.min),\(Int.max)", "\(Int.min),\(Int.max)")
        partOne.expect("A is at \(Int.max),0\nSHOVEL is +0,+0 from A", "\(Int.max),0")
        partOne.expect("A is at \(Int.max),0\nSHOVEL is +1,+0 from A", throws: .overflow)
        // Refused although the answer fits: solving for SHOVEL negates Int.min on the way.
        partOne.expect("A is at \(Int.min),0\nA is +0,+0 from SHOVEL", throws: .overflow)
        partOne.expect("A is at 0,0\nA is \(Int.min),+0 from SHOVEL", throws: .overflow)
    }

    @Test func fractionsBeyondInt() {
        // Each step doubles the distance from A, or halves it.
        for (steps, answer) in [(62, "\(1 << 62),0"), (70, nil)] {
            var doubling = "A is at 0,0\nBA is at 1,0\n"
            for i in 0..<steps { doubling += "\(name(i)) is between A and \(name(i + 1))\n" }
            doubling += "SHOVEL is +0,+0 from \(name(steps))"
            if let answer {
                partOne.expect(doubling, answer)
            } else {
                partOne.expect(doubling, throws: .overflow)
            }
        }
        var halving = "A is at 0,0\nBA is at 1,0\n"
        for i in 0..<70 { halving += "\(name(i + 1)) is between A and \(name(i))\n" }
        partOne.expect(halving + "SHOVEL is +0,+0 from \(name(70))", throws: .overflow)
    }

    /// Every definition is stale until the last line, so that reading the target updates them all.
    @Test func aLongChainNeedsNoRecursion() {
        let length = 20_000
        var chain = "SHOVEL is +1,-1 from \(name(0))\n"
        for i in 0..<length { chain += "\(name(i)) is +1,-1 from \(name(i + 1))\n" }
        partOne.expect(chain + "\(name(length)) is at 0,0", "\(length + 1),\(-length - 1)")
        partOne.expect(chain, throws: .noAnswer)
    }

    /// True statements about random places, so that an answer can be checked against the place itself.
    /// Places are in half units, as the midpoint of two locations may lie between grid points.
    @Test func versionsAgreeOnRandomInputs() {
        var random = SeededGenerator(seed: 7)
        let names = ["SHOVEL", "X", "A", "B", "C", "D", "E"]
        var answers = 0
        var contradictions = 0
        for _ in 0..<3000 {
            let places = names.map { _ in
                (Int.random(in: -3...3, using: &random), 2 * Int.random(in: 0...1, using: &random))
            }
            var lines: [String] = []
            for _ in 0..<Int.random(in: 3...60, using: &random) {
                let (z, a, b) = (
                    Int.random(in: 0..<7, using: &random), Int.random(in: 0..<7, using: &random),
                    Int.random(in: 0..<7, using: &random)
                )
                let (dx, dy) = (places[z].0 - places[a].0, places[z].1 - places[a].1)
                if places[a].0 + places[b].0 == 2 * places[z].0, places[a].1 + places[b].1 == 2 * places[z].1
                {
                    lines.append("\(names[z]) is between \(names[a]) and \(names[b])")
                } else if dx % 2 == 0, Int.random(in: 0..<3, using: &random) == 0 {
                    lines.append("\(names[z]) is \(dx / 2),\(dy / 2) from \(names[a])")
                } else if places[z].0 % 2 == 0, Int.random(in: 0..<8, using: &random) == 0 {
                    lines.append("\(names[z]) is at \(places[z].0 / 2),\(places[z].1 / 2)")
                }
            }
            let truth = lines.joined(separator: "\n")
            let lie = truth + "\n\(names[2]) is 5,5 from \(names[3])"
            for (target, part) in [partOne, partTwo].enumerated() {
                part.expectAgreement(truth)
                part.expectAgreement(lie)
                if part.reference.outcome(lie) == .failure(AoCError.malformed("").kind) {
                    contradictions += 1
                }
                let outcome = part.reference.outcome(truth)
                if outcome == .failure(AoCError.noAnswer.kind) { continue }
                #expect(outcome == .answer("\(places[target].0 / 2),\(places[target].1 / 2)"))
                #expect(places[target].0 % 2 == 0)
                answers += 1
            }
        }
        #expect(answers > 1000 && contradictions > 1000)
    }

    /// Distinct names of capital letters: BA, BB, … (never `A`, `X` or `SHOVEL`).
    private func name(_ number: Int) -> String {
        var (rest, letters) = (number, "")
        repeat {
            letters = String(UnicodeScalar(UInt8(ascii: "A") + UInt8(rest % 26))) + letters
            rest /= 26
        } while rest > 0
        return "B" + letters
    }
}
