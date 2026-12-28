import Testing

@testable import AdventOfCode

struct Day10Tests {
    let day = Day10.day
    let partOne = Day10.day.parts[0]
    let partTwo = Day10.day.parts[1]

    @Test func examples() {
        let example = Data.example(day: 10)
        partOne.expect(example, 48384)
        partTwo.expect(example, 21 * 16 * 34)
        let regions = blocks(example)
        #expect(regions.count == 3)
        for (region, (fewestMoves, fewestBroadcasts)) in zip(regions, [(28, 21), (36, 16), (48, 34)]) {
            partOne.expect(region, fewestMoves)
            partTwo.expect(region, fewestBroadcasts)
        }
        // The naive version must not abstain here, or it checks nothing.
        #expect(partOne.outcomes(example).count == 2)
        #expect(partTwo.outcomes(example).count == 3)
    }

    @Test func oneRobotNeedsTheSameInBothParts() {
        for (region, distance) in [("@S", 1), ("#####\n#@.S#\n#####", 2), ("S...@.S", 2), ("@#S\n...", 4)] {
            day.expect(region, distance)
        }
    }

    @Test func broadcastsMoveEveryRobot() {
        // Equal compartments move as one.
        partOne.expect("@.S#@.S", 4)
        partTwo.expect("@.S#@.S", 2)
        // The second robot arrives first and waits against the wall.
        partOne.expect("@..S#@S", 4)
        partTwo.expect("@..S#@S", 3)
        // The second robot is driven past its shelter and has to come back.
        day.expect("@..#@S.\n##S####", 4)
        // Whatever shelters one robot drives the other away.
        partOne.expect("@S#S@", 2)
        partTwo.expect("@S#S@", throws: .noAnswer)
    }

    @Test func aRobotWithoutAShelterHasNoAnswer() {
        for region in ["@", "@..", "@.#S", "@S#@.", "@S\n\n@"] {
            day.expect(region, throws: .noAnswer)
        }
    }

    @Test func aRegionWithoutRobotsNeedsNothing() {
        for input in ["#", "S.S", "@S\n\n...\n"] {
            day.expect(input, 0)
        }
    }

    @Test func emptyInput() {
        for input in ["", "\n", "\r\n\n"] {
            day.expect(input, throws: .noAnswer)
        }
    }

    @Test func lineEndingsAndRaggedRows() {
        for input in ["\n\n@.S\n\n\n@S\n", "@.S\r\n\r\n@S\r\n\r\n"] {
            day.expect(input, 2)
        }
        day.expect("@.\n.\n.S", 3)
    }

    @Test func malformedTiles() {
        for input in ["@x", "@S\n\n@s", "@S ", " \n@S", "@\rS", "@é"] {
            day.expect(input, throws: .malformed(""))
        }
    }

    @Test func robotsInOneCompartmentAreRefused() {
        for input in ["@S@S", "@.S\n..S\n@.."] {
            day.expect(input, throws: .unsupported(""))
        }
    }

    @Test func overflow() {
        let region = "@.......S\n\n"  // 8 = 2^3 moves
        day.expect(String(repeating: region, count: 20), 1 << 60)
        day.expect(String(repeating: region, count: 21), throws: .overflow)
    }

    @Test func jointPositionsMustFitIn64Bits() {
        // Four tiles take two bits.
        let robots = { Array(repeating: "@..S", count: $0).joined(separator: "#") }
        partTwo.expect(robots(32), 3)
        partTwo.expect(robots(33), throws: .unsupported(""))
        partOne.expect(robots(33), 99)
    }

    @Test func tooManyJointPositionsAreRefused() throws {
        // Twelve robots move as one over four tiles. Their 24 bits are too many for the flat array of best.
        let region = try Day10.Region([Array(Array(repeating: "@..S", count: 12).joined(separator: "#").utf8)]
        )
        let robots = try Day10.compartments(of: region)
        for search in [Day10.fewestBroadcasts, Day10.fewestBroadcastsBest] {
            #expect(try search(robots, 4) == 3)
            #expect(throws: AoCError.unsupported("too many joint positions")) { try search(robots, 3) }
        }
    }

    @Test func compartmentsTooLargeForAPairTable() {
        var random = SeededGenerator(seed: 10)
        for _ in 0..<10 {
            // 13 x 13 mazes have 71 tiles: two of them exceed the limit of 4,096 pairs.
            let region = beside((0..<2).map { _ in maze(rooms: 6, using: &random) })
            #expect(partTwo.outcomes(region).count == 3)
            day.expectAgreement(region)
        }
    }

    @Test func versionsAgreeOnRandomMazes() {
        var random = SeededGenerator(seed: 10)
        var solvable = 0
        for _ in 0..<150 {
            // Four rooms have at most 8 tiles, so five robots stay within the naive version's limit.
            let regions = (0..<Int.random(in: 1...2, using: &random)).map { _ in
                beside(
                    (0..<Int.random(in: 1...5, using: &random)).map { _ in maze(rooms: 2, using: &random) })
            }
            let input = regions.joined(separator: "\n\n")
            #expect(partTwo.outcomes(input).count == 3)
            day.expectAgreement(input)
            if case .answer = partTwo.reference.outcome(input) { solvable += 1 }
        }
        #expect((25...125).contains(solvable))
    }

    /// Eight robots are too many for the naive version and for the flat array of the best one. The
    /// shelters stand where a random broadcast leads, as eight random ones hardly ever work out.
    @Test func manyRobotsAgree() throws {
        var random = SeededGenerator(seed: 10)
        for _ in 0..<30 {
            let word = (0..<20).map { _ in Int.random(in: 0..<4, using: &random) }
            var mazes: [[[Character]]] = []
            while mazes.count < 8 {
                var maze = maze(rooms: 2, openings: 0, shelters: 0...0, using: &random)
                let region = try Day10.Region(maze.map { Array(String($0).utf8) })
                let end = word.reduce(region.robots[0], region.move)
                if end == region.robots[0] { continue }
                maze[end.row][end.column] = "S"
                mazes.append(maze)
            }
            let outcomes = partTwo.outcomes(beside(mazes)).map(\.outcome)
            #expect(outcomes.count == 2 && outcomes[0] == outcomes[1])
            guard case .answer(let answer) = outcomes[0] else {
                Issue.record("no answer, though a broadcast of 20 exists")
                continue
            }
            #expect((1...20).contains(Int(answer)!))
        }
    }

    private func blocks(_ input: String) -> [String] {
        input.split(separator: "\n", omittingEmptySubsequences: false).split(whereSeparator: \.isEmpty)
            .map { $0.joined(separator: "\n") }
    }

    /// Joins compartments of the same height into one region.
    private func beside(_ mazes: [[[Character]]]) -> String {
        mazes[0].indices.map { row in mazes.map { String($0[row]) }.joined() }.joined(separator: "\n")
    }

    /// A walled random maze of `rooms` x `rooms` with a robot, some shelters and up to `openings` extra
    /// openings, which make cycles.
    private func maze(
        rooms: Int, openings: Int = 1, shelters: ClosedRange<Int> = 1...2, using random: inout SeededGenerator
    ) -> [[Character]] {
        let size = 2 * rooms + 1
        var tiles = Array(repeating: Array(repeating: Character("#"), count: size), count: size)
        var path = [(row: 1, column: 1)]
        tiles[1][1] = "."
        while let (row, column) = path.last {
            let closed = [(-2, 0), (2, 0), (0, -2), (0, 2)].filter { step in
                let (nextRow, nextColumn) = (row + step.0, column + step.1)
                return tiles.indices.contains(nextRow) && tiles.indices.contains(nextColumn)
                    && tiles[nextRow][nextColumn] == "#"
            }
            guard let step = closed.randomElement(using: &random) else {
                path.removeLast()
                continue
            }
            tiles[row + step.0 / 2][column + step.1 / 2] = "."
            tiles[row + step.0][column + step.1] = "."
            path.append((row + step.0, column + step.1))
        }
        for _ in 0..<Int.random(in: 0...openings, using: &random) {
            // An inner wall between two rooms beside each other.
            let row = 2 * Int.random(in: 0..<rooms, using: &random) + 1
            tiles[row][2 * Int.random(in: 1..<rooms, using: &random)] = "."
        }
        var free = tiles.indices.flatMap { row in
            tiles.indices.filter { tiles[row][$0] == "." }.map { (row, $0) }
        }
        free.shuffle(using: &random)
        for (tile, (row, column)) in zip(["@", "S", "S"].prefix(Int.random(in: 2...3, using: &random)), free)
        {
            tiles[row][column] = Character(tile)
        }
        return tiles
    }
}
