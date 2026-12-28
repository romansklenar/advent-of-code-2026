import Testing

@testable import AdventOfCode

struct Day03Tests {
    let day = Day03.day
    let partOne = Day03.day.parts[0]
    let partTwo = Day03.day.parts[1]

    @Test func examples() {
        let example = Data.example(day: 3)
        partOne.expect(example, 5)
        partTwo.expect(example, 6)
    }

    @Test func rotatedSquaresCountOnlyInPartTwo() {
        // Sides of (right 2, down 1), then of (right 1, down 1).
        for map in [".#..\n...#\n#...\n..#.", ".#.\n#.#\n.#."] {
            partOne.expect(map, 0)
            partTwo.expect(map, 1)
        }
    }

    @Test func otherShapesAreNotSquares() {
        // A rectangle, a parallelogram, a square with a missing corner.
        for map in ["#..#\n....\n#..#", "##..\n.##.", "#.#\n...\n#.."] {
            day.expect(map, 0)
        }
    }

    @Test func squaresDoNotWrapRoundTheEdge() {
        // The missing corner, one cell off the left edge, is a tree at the end of the row above.
        partTwo.expect("....\n#..#\n.#..\n#...", 0)
        partTwo.expect("......\n.#..#.\n..#...\n.#....", 0)
    }

    @Test func fullMapsFollowTheFormula() {
        for (height, width) in [(1, 1), (1, 6), (6, 1), (2, 2), (3, 8), (8, 3), (9, 9)] {
            let map = Array(repeating: String(repeating: "#", count: width), count: height)
                .joined(separator: "\n")
            // An upright bounding box of side s holds s squares, one of them parallel to the map.
            let boxes = (1...9).map { (side: $0, count: max(0, height - $0) * max(0, width - $0)) }
            partOne.expect(map, boxes.reduce(0) { $0 + $1.count })
            partTwo.expect(map, boxes.reduce(0) { $0 + $1.side * $1.count })
        }
    }

    @Test func mapsWithoutTreesHaveNoSquares() {
        for map in [".", "...\n...\n...", "#", "...\n.#.\n..."] {
            day.expect(map, 0)
        }
    }

    @Test func emptyMapsHaveNoAnswer() {
        for input in ["", "\n", "\r\n \n"] {
            day.expect(input, throws: .noAnswer)
        }
    }

    @Test func anyWhitespaceSeparatesRows() {
        for map in ["##\n##", "\n##\n##\n\n", "##\r\n##\r\n", "  ##\n\n\t##  "] {
            day.expect(map, 1)
        }
    }

    @Test func malformedMaps() {
        for map in ["##\n#", "#\n##", "##\n##\n###", "##\n#x", "# #\n###", "##\n#é", "O"] {
            day.expect(map, throws: .malformed(""))
        }
    }

    @Test func raggedMapsDoNotReserveTheirBoundingBox() {
        let map = String(repeating: ".", count: 200_000) + String(repeating: "\n.", count: 200_000)
        day.expect(map, throws: .malformed(""))
    }

    @Test func versionsAgreeOnRandomMaps() {
        var random = SeededGenerator(seed: 3)
        for _ in 0..<500 {
            let width = Int.random(in: 1...12, using: &random)
            let height = Int.random(in: 1...12, using: &random)
            let trees = Int.random(in: 1...9, using: &random)
            let rows = (0..<height).map { _ in
                String((0..<width).map { _ in Int.random(in: 0..<10, using: &random) < trees ? "#" : "." })
            }
            let map = rows.joined(separator: "\n")
            day.expectAgreement(map)
        }
    }
}
