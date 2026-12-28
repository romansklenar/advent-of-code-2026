import Testing

@testable import AdventOfCode

struct Day09Tests {
    let day = Day09.day
    let partOne = Day09.day.parts[0]
    let partTwo = Day09.day.parts[1]

    @Test func examples() {
        for (example, repaired, loop) in [(0, 290521, 662985), (2, 50104, 50104), (3, 1_853_455, 2_663_193)] {
            let board = Data.example(day: 9, example)
            partOne.expect(board, repaired)
            partTwo.expect(board, loop)
            let windows = "\r\n" + board.split(separator: "\n").joined(separator: "\r\n") + "\r\n\r\n"
            partOne.expect(windows, repaired)
            partTwo.expect(windows, loop)
        }
    }

    @Test func emptyBoards() {
        // The smallest loop, all of it damaged: F7 above LJ.
        let smallest = 5 * 1 + 7 * 1001 + 11 * 2 + 13 * 1002
        day.expect("..\n..", smallest)
        // Only the corners follow, and there are several loops.
        let corners = 5 * 1 + 7 * 3001 + 11 * 4 + 13 * 3004
        partOne.expect(emptyBoard(4, 4), corners)
        partTwo.expect(emptyBoard(4, 4), throws: .noAnswer)
        // The corners force a ring around the middle, which is then left without neighbours.
        day.expect(emptyBoard(3, 3), throws: .noAnswer)
        // A loop on a grid has an even length.
        partOne.expect(emptyBoard(5, 5), 5 * 1 + 7 * 4001 + 11 * 5 + 13 * 4005)
        partTwo.expect(emptyBoard(5, 5), throws: .noAnswer)
    }

    /// Thousands of guesses on top of each other. The reference alone: the naive version refuses.
    @Test func manyGuesses() {
        #expect(partTwo.reference.outcome(emptyBoard(100, 100)) == .failure(AoCError.noAnswer.kind))
    }

    /// Without a search: the colours of a chessboard are not balanced, on an odd board or on this even one.
    @Test func unbalancedColours() {
        for board in [emptyBoard(9, 9), emptyBoard(101, 101), "#......\n.......\n......."] {
            #expect(partTwo.reference.outcome(board) == .failure(AoCError.noAnswer.kind))
        }
        day.expectAgreement("...#\n....\n.#..\n....")
    }

    /// Two rooms, each with one tile too many of a different colour: balanced, but without a loop.
    @Test func hardBoardsAreRefused() {
        let rooms = Array(repeating: ".......##.......", count: 7).joined(separator: "\n")
        #expect(partTwo.reference.outcome(rooms) == .unsupported)
        #expect(partTwo.naive?.outcome(rooms) == .unsupported)
        // The wall between the rooms must not make every guess dearer.
        let row = "......." + String(repeating: "#", count: 10_000) + "......."
        let farApart = Array(repeating: row, count: 7).joined(separator: "\n")
        #expect(partTwo.reference.outcome(farApart) == .unsupported)
        // Large boards cost the naive version memory, so it tries fewer shapes there.
        #expect(partTwo.naive?.outcome(emptyBoard(200, 200)) == .unsupported)
    }

    @Test func twoLoopsAreNotOne() {
        let first = 5 * 1 + 7 * 1001 + 11 * 2 + 13 * 1002
        let second = 5 * 2001 + 7 * 3001 + 11 * 2002 + 13 * 3002
        for board in ["F7F7\nLJLJ", "F7..\nLJ.."] {
            partTwo.expect(board, throws: .noAnswer)
        }
        partOne.expect("F7F7\nLJLJ", first + second)
        partTwo.expect("..#..\n..#..", throws: .noAnswer)
    }

    @Test func contradictoryBoards() {
        for board in [
            ".", "..", "-", "#.#", "|.\n..", "-.\n..", "F#\n..", "...\n.#.\n.J#", "FJ\nLJ", "7F\nLJ",
            "F7\nL.\n..",
        ] {
            day.expect(board, throws: .noAnswer)
        }
    }

    @Test func boardsWithoutTraces() {
        for board in ["", "\n\r\n", "##\n##"] {
            partOne.expect(board, 0)
            partTwo.expect(board, throws: .noAnswer)
        }
    }

    @Test func malformedBoards() {
        for board in [
            "..\n.", ".\n..", "..\n\n..", "..\n.x", "..\n.f", "..\n. ", " ", "..\n.é", "..\n.\0", "..\r..",
        ] {
            day.expect(board, throws: .malformed(""))
        }
    }

    /// Boards drawn from a known loop: whatever is hidden, part two finds that loop or, when there are
    /// others, no answer. Many of them need guesses, right and wrong ones.
    @Test func hiddenLoops() {
        var random = SeededGenerator(seed: 9)
        var unique = 0
        var compared = 0
        for round in 0..<600 {
            let loop = randomLoop(&random)
            day.expect(loop.board(hiding: 0, &random), loop.printTime)

            let board = loop.board(hiding: 40 + round % 61, &random)
            partOne.expectAgreement(board)
            // The naive version gives up on the few boards that need too many attempts.
            if partTwo.outcomes(board).count == partTwo.versions.count {
                partTwo.expectAgreement(board)
                compared += 1
            }
            switch partTwo.reference.outcome(board) {
            case .answer(let answer):
                unique += 1
                #expect(answer == loop.printTime.description)
            case let failure:
                #expect(failure == .failure(AoCError.noAnswer.kind))
            }
        }
        #expect((200..<600).contains(unique), "\(unique) unique")
        #expect(compared > 500, "\(compared) compared")
    }

    @Test func randomTiles() {
        var random = SeededGenerator(seed: 10)
        for _ in 0..<2000 {
            let width = Int.random(in: 1...5, using: &random)
            let rows = (0..<Int.random(in: 1...5, using: &random)).map { _ in
                String((0..<width).map { _ in "..............#|-F7LJ".randomElement(using: &random)! })
            }
            let board = rows.joined(separator: "\n")
            day.expectAgreement(board)
        }
    }

    private func emptyBoard(_ width: Int, _ height: Int) -> String {
        Array(repeating: String(repeating: ".", count: width), count: height).joined(separator: "\n")
    }

    /// Joins 2 × 2 loops along a random tree of blocks. Blocks the tree does not reach are obstructions.
    private func randomLoop(_ random: inout SeededGenerator) -> KnownLoop {
        let (width, height) = (Int.random(in: 1...4, using: &random), Int.random(in: 1...4, using: &random))
        var loop = KnownLoop(
            rows: Array(repeating: Array(repeating: "#", count: 2 * width), count: 2 * height))
        loop.place(0, 0)
        for _ in 0..<(4 * width * height) {
            let (row, column) = (
                2 * Int.random(in: 0..<height, using: &random), 2 * Int.random(in: 0..<width, using: &random)
            )
            let isDown = Bool.random(using: &random)
            let (nextRow, nextColumn) = isDown ? (row + 2, column) : (row, column + 2)
            guard nextRow < 2 * height, nextColumn < 2 * width,
                (loop.rows[row][column] == "#") != (loop.rows[nextRow][nextColumn] == "#")
            else { continue }
            if loop.rows[row][column] == "#" {
                loop.place(row, column)
            } else {
                loop.place(nextRow, nextColumn)
            }
            if isDown { loop.joinDown(row, column) } else { loop.joinRight(row, column) }
        }
        return loop
    }
}

private struct KnownLoop {
    var rows: [[Character]]

    var printTime: Int {
        let times: [Character: Int] = ["|": 2, "-": 3, "F": 5, "7": 7, "L": 11, "J": 13]
        var total = 0
        for (y, row) in rows.enumerated() {
            for (x, tile) in row.enumerated() { total += (times[tile] ?? 0) * (1 + y + 1000 * x) }
        }
        return total
    }

    mutating func place(_ row: Int, _ column: Int) {
        rows[row].replaceSubrange(column..<column + 2, with: "F7")
        rows[row + 1].replaceSubrange(column..<column + 2, with: "LJ")
    }

    /// Opens the facing sides of two blocks and connects them: `)(` becomes `=`.
    mutating func joinRight(_ row: Int, _ column: Int) {
        for x in [column + 1, column + 2] {
            let outward: (Character, Character) = x == column + 1 ? ("L", "F") : ("J", "7")
            // The upper tile gives up "down", the lower one "up", for the side towards the other block.
            rows[row][x] = rows[row][x] == "|" ? outward.0 : "-"
            rows[row + 1][x] = rows[row + 1][x] == "|" ? outward.1 : "-"
        }
    }

    mutating func joinDown(_ row: Int, _ column: Int) {
        for y in [row + 1, row + 2] {
            let outward: (Character, Character) = y == row + 1 ? ("7", "F") : ("J", "L")
            rows[y][column] = rows[y][column] == "-" ? outward.0 : "|"
            rows[y][column + 1] = rows[y][column + 1] == "-" ? outward.1 : "|"
        }
    }

    func board(hiding percent: Int, _ random: inout SeededGenerator) -> String {
        rows.map { row in
            String(row.map { $0 != "#" && Int.random(in: 0..<100, using: &random) < percent ? "." : $0 })
        }.joined(separator: "\n")
    }
}
