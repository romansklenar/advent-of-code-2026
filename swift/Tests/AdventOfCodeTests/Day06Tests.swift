import Testing

@testable import AdventOfCode

struct Day06Tests {
    typealias Point = Day06.Point

    let day = Day06.day
    let partOne = Day06.day.parts[0]
    let partTwo = Day06.day.parts[1]

    static let exampleAnchors: [Day06.Anchor] = [
        (1, Point(x: 11, y: 20)), (2, Point(x: 10, y: 22)), (3, Point(x: 12, y: 20)),
    ]

    /// Part two with other anchors and another wanted light than the puzzle's.
    func locating(_ wanted: Int, _ anchors: [Day06.Anchor] = exampleAnchors) -> Part {
        Part(
            naive: { try Day06.layOutNaive($0).locate(wanted, anchors: anchors) },
            reference: { try Day06.layOut($0).locate(wanted, anchors: anchors) })
    }

    /// The wires of a grid of lights, each listed once.
    func wires(_ rows: [[Int]]) -> [(Int, Int)] {
        var wires: [(Int, Int)] = []
        for (y, row) in rows.enumerated() {
            for (x, id) in row.enumerated() {
                if x + 1 < row.count { wires.append((id, row[x + 1])) }
                if y + 1 < rows.count { wires.append((id, rows[y + 1][x])) }
            }
        }
        return wires
    }

    func text(_ wires: [(Int, Int)]) -> String { wires.map { "\($0)-\($1)" }.joined(separator: "\n") }

    func expectNoGrid(_ input: String, sourceLocation: SourceLocation = #_sourceLocation) {
        day.expect(input, throws: .malformed(""), sourceLocation: sourceLocation)
    }

    @Test func examples() {
        let example = Data.example(day: 6)
        partOne.expect(example, 6)
        locating(7).expect(example, "12,22")
        partTwo.expect(example, throws: .noAnswer)  // there is no light 2026
    }

    @Test func everyLightOfTheExample() {
        // Read from the drawing in the puzzle, turned so that the anchors fit.
        let rows = [[3, 8, 7], [1, 6, 5], [4, 9, 2]]
        for (column, row) in rows.enumerated() {
            for (y, id) in row.enumerated() {
                locating(id).expect(Data.example(day: 6), "\(12 - column),\(20 + y)")
            }
        }
    }

    @Test func evenSideHasNoMiddle() {
        partOne.expect("1-2,3\n4-2,3", throws: .noAnswer)
        partOne.expect(text(wires((0..<4).map { y in (0..<4).map { x in 4 * y + x } })), throws: .noAnswer)
        let square: [Day06.Anchor] = [(1, Point(x: 0, y: 0)), (2, Point(x: 0, y: 1)), (3, Point(x: 1, y: 0))]
        locating(4, square).expect("1-2,3\n4-2,3", "1,1")
    }

    @Test func emptyInputHasNoAnswer() {
        for input in ["", "\n", " \r\n\n"] {
            day.expect(input, throws: .noAnswer)
        }
    }

    @Test func anchorsWithoutAUniquePlacement() {
        // 1 2 3
        // 4 5 6
        // 7 8 9
        let grid = text(wires([[1, 2, 3], [4, 5, 6], [7, 8, 9]]))
        let line: [Day06.Anchor] = [(1, Point(x: 5, y: 5)), (2, Point(x: 5, y: 4)), (3, Point(x: 5, y: 3))]
        locating(6, line).expect(grid, throws: .noAnswer)  // on either side of the line
        locating(3, line).expect(grid, "5,3")  // on the line: both placements agree

        let scaled: [Day06.Anchor] = [(1, Point(x: 0, y: 0)), (3, Point(x: 4, y: 0)), (7, Point(x: 0, y: 4))]
        locating(5, scaled).expect(grid, throws: .noAnswer)
        let onOnePoint: [Day06.Anchor] = [
            (1, Point(x: 0, y: 0)), (3, Point(x: 0, y: 0)), (7, Point(x: 0, y: 0)),
        ]
        locating(5, onOnePoint).expect(grid, throws: .noAnswer)
        let missing: [Day06.Anchor] = [
            (1, Point(x: 0, y: 0)), (10, Point(x: 1, y: 0)), (7, Point(x: 0, y: 1)),
        ]
        locating(5, missing).expect(grid, throws: .noAnswer)
    }

    @Test func repeatedWiresAndBlankSpace() {
        let example = Data.example(day: 6)
        partOne.expect(example + "\n8-7\n7-8\n", 6)  // a wire from both ends, and twice
        partOne.expect("\n\n" + example.split(separator: "\n").joined(separator: "\r\n") + "\r\n\r\n", 6)
        partOne.expect(example + "\n+7-08", 6)  // the same light in another spelling
    }

    @Test func malformedLines() {
        let example = Data.example(day: 6)
        for line in ["7", "7-", "-7", "7-8,", "7-,8", "7-8-9", "7--8", "a-8", "7-b", "7-7", "7- 8", "٣-8"] {
            expectNoGrid(example + "\n" + line)
        }
        expectNoGrid(example + "\n7-9223372036854775808")
    }

    @Test func overflow() {
        let grid = text(wires([[1, 2, 3], [4, 5, 6], [7, 8, 9]]))
        for x in [Int.max, Int.min] {
            let anchors: [Day06.Anchor] = [
                (1, Point(x: x, y: 0)), (3, Point(x: x, y: 2)), (7, Point(x: 0, y: 0)),
            ]
            locating(5, anchors).expect(grid, throws: .overflow)
        }
    }

    @Test func largestID() {
        partOne.expect(text(wires([[1, 2, 3], [4, Int.max, 6], [7, 8, 9]])), Int.max)
    }

    @Test func wiresThatAreNoGrid() {
        expectNoGrid("1-2")
        expectNoGrid("1-2,3\n2-3")  // a triangle
        expectNoGrid("1-2,3,4,5,6")  // a fifth wire
        expectNoGrid(text(wires([[1, 2, 3], [4, 5, 6]])))  // not square
        expectNoGrid(text((1...9).map { ($0, $0 % 9 + 1) }))  // a ring
        // A 3 × 3 torus: no light has two wires.
        let right = [(1, 2), (2, 3), (3, 1), (4, 5), (5, 6), (6, 4), (7, 8), (8, 9), (9, 7)]
        let down = (1...9).map { ($0, ($0 + 2) % 9 + 1) }
        expectNoGrid(text(right + down))
        // Two separate squares, and a 3 × 3 grid beside one.
        expectNoGrid("1-2,3\n4-2,3\n5-6,7\n8-6,7")
        expectNoGrid(Data.example(day: 6) + "\n11-12,13\n14-12,13")
    }

    @Test func everyMissingExtraOrMovedWire() {
        let rows = [[1, 2, 3, 4], [5, 6, 7, 8], [9, 10, 11, 12], [13, 14, 15, 16]]
        let grid = wires(rows)
        for removed in grid.indices {
            var fewer = grid
            fewer.remove(at: removed)
            expectNoGrid(text(fewer))
            for a in 1...16 {
                for b in 1..<a where !grid.contains(where: { $0 == (a, b) || $0 == (b, a) }) {
                    if removed == 0 { expectNoGrid(text(grid + [(a, b)])) }
                    // The number of wires is right, only this one is in the wrong place.
                    expectNoGrid(text(fewer + [(a, b)]))
                }
            }
        }
    }

    @Test func randomGrids() {
        var random = SeededGenerator(seed: 6)
        for _ in 0..<300 {
            let side = Int.random(in: 2...9, using: &random)
            let ids = Array((1...200).shuffled(using: &random).prefix(side * side))
            let rows = (0..<side).map { y in Array(ids[y * side..<(y + 1) * side]) }

            // Each wire from a random end, some from both, in random order, some in one line.
            var lists: [Int: [Int]] = [:]
            for (a, b) in wires(rows) {
                let end = Int.random(in: 0..<3, using: &random)
                if end != 0 { lists[a, default: []].append(b) }
                if end != 1 { lists[b, default: []].append(a) }
            }
            let input = lists.sorted { $0.key < $1.key }.shuffled(using: &random)
                .map { id, others in "\(id)-" + others.map(String.init).joined(separator: ",") }
                .joined(separator: "\n")

            if side % 2 == 1 {
                partOne.expect(input, rows[side / 2][side / 2])
            } else {
                partOne.expect(input, throws: .noAnswer)
            }

            // The grid turned and flipped at random, then shifted. Three corners fix the placement.
            let (swap, flipX, flipY) = (
                Bool.random(using: &random), Bool.random(using: &random), Bool.random(using: &random)
            )
            let shift = Point(
                x: .random(in: -50...50, using: &random), y: .random(in: -50...50, using: &random))
            func spot(_ x: Int, _ y: Int) -> Point {
                let (a, b) = swap ? (y, x) : (x, y)
                return Point(x: (flipX ? -a : a) + shift.x, y: (flipY ? -b : b) + shift.y)
            }
            let last = side - 1
            let anchors: [Day06.Anchor] = [
                (rows[0][0], spot(0, 0)), (rows[0][last], spot(last, 0)), (rows[last][0], spot(0, last)),
            ]
            let (x, y) = (Int.random(in: 0..<side, using: &random), Int.random(in: 0..<side, using: &random))
            locating(rows[y][x], anchors).expect(input, "\(spot(x, y).x),\(spot(x, y).y)")
        }
    }
}
