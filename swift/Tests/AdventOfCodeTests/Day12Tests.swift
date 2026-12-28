import Testing

@testable import AdventOfCode

/// The naive version can draw only small maps, so many tests call both versions directly with fewer
/// than the eight expansions of the puzzle.
struct Day12Tests {
    typealias Description = (name: Character, recursive: [String], mundane: [String])

    let partOne = Day12.day.parts[0]
    let closed: Description = ("x", ["xxx", "xxx", "xxx"], ["###", "###", "###"])

    @Test func examples() throws {
        let example = Data.example(day: 12)
        partOne.expect(example, 19_472_200)
        try expect(example, expansions: 0, 40)
        for expansions in 1...2 {
            let drawn = try Day12.fewestStepsNaive(example, expansions: expansions)
            #expect(try Day12.fewestSteps(example, expansions: expansions) == drawn)
        }
    }

    @Test(.enabled(if: Data.input(day: 12) != nil)) func realInputWithoutExpansions() throws {
        let input = try #require(Data.input(day: 12))
        let drawn = try Day12.fewestStepsNaive(input, expansions: 0)
        #expect(try Day12.fewestSteps(input, expansions: 0) == drawn)
    }

    @Test func blankLinesAndLineEndingsDoNotMatter() {
        let lines = Data.example(day: 12).split(separator: "\n")
        for separator in ["\n", "\r\n", " \n\n\t"] {
            partOne.expect("\n \n" + lines.joined(separator: separator) + "\r\n\r\n", 19_472_200)
        }
    }

    @Test func aRoomOfOneCell() {
        partOne.expect(schematic(("T", ["T"], ["."])), 0)
        partOne.expect(schematic(("T", ["T"], ["#"])), throws: .noAnswer)
    }

    @Test func aStraightCorridor() throws {
        let input = corridor(side: 3)
        try expect(input, expansions: 0, 8)
        try expect(input, expansions: 2, 80)
        partOne.expect(input, 59_048)
    }

    @Test func noWayAcross() {
        let plan = ["xxx", "TTT", "xxx"]
        for floor in [["###", ".#.", "###"], ["###", "#..", "###"], ["#.#", "#.#", "#.#"]] {
            partOne.expect(schematic(("T", plan, floor), closed), throws: .noAnswer)
        }
        partOne.expect(
            schematic(("T", ["xxx", "TxT", "xxx"], ["###", "...", "###"]), closed), throws: .noAnswer)
    }

    @Test func openingsOffTheMiddleOfASide() throws {
        // The corner of a floor, and a map that can be crossed in every row: the naive version walks
        // them, four doors per room cannot describe them.
        let corner = schematic(("T", ["xxx", "TTT", "xxx"], ["###", "...", ".##"]), closed)
        let everywhere = schematic(("T", ["TTT", "TTT", "TTT"], ["#.#", "...", "#.#"]))
        for input in [corner, everywhere] {
            #expect(try Day12.fewestStepsNaive(input, expansions: 0) == 8)
            #expect(throws: AoCError.self) { try Day12.fewestSteps(input, expansions: 0) }
            partOne.expect(input, throws: .unsupported(""))
        }

        // A dead end is harmless, and so is a room that the workshop does not contain.
        let deadEnd = schematic(
            (
                "T", ["xxxxx", "xxxxx", "TTTTT", "xxxxx", "xxxxx"],
                ["#.###", "#####", ".....", "#####", "#####"]
            ),
            ("x", Array(repeating: "xxxxx", count: 5), Array(repeating: "#####", count: 5)))
        try expect(deadEnd, expansions: 0, 24)
        let unused = corridor(side: 3) + schematic(("u", ["uuu", "uuu", "uuu"], ["...", "...", "..."]))
        partOne.expect(unused, 59_048)
    }

    @Test func malformedSchematics() {
        let plan = ["TTT", "TTT", "TTT"]
        let floor = ["###", "...", "###"]
        let room: Description = ("T", plan, floor)
        for input in [
            // Rooms: no T, one unknown, one described twice.
            schematic(closed), schematic(("T", ["TTT", "T?T", "TTT"], floor)), schematic(room, room),
            // Diagrams: missing, ragged, an even side, different sides, not a cell.
            "Room \"T\":", schematic(("T", plan, [])), schematic(("T", plan, ["###", "..", "###"])),
            schematic(("T", ["TT", "TT"], ["..", ".."])), schematic(room, ("a", ["a"], ["."])),
            schematic(("T", plan, ["###", ".T.", "###"])),
            // Titles.
            "T\n" + schematic(room), "Room \"T\"\nT\n.", "Room \"TT\":\nT\n.", "Room \"é\":\nT\n.", "Room \"",
        ] {
            partOne.expect(input, throws: .malformed(""))
        }
    }

    @Test func emptyInput() {
        for input in ["", "\n \r\n"] { partOne.expect(input, throws: .noAnswer) }
    }

    @Test func overflow() {
        // The corridor is one step shorter than the map is wide: side to the power of ten.
        partOne.expect(corridor(side: 77), (0..<10).reduce(1) { width, _ in width * 77 } - 1)
        partOne.expect(corridor(side: 79), throws: .overflow)
    }

    @Test func versionsAgreeOnRandomSchematics() {
        var random = SeededGenerator(seed: 12)
        var (answers, blocked, refused) = (0, 0, 0)
        for _ in 0..<600 {
            let input = randomSchematic(using: &random)
            for expansions in 0...2 {
                let drawn = Version("naive") { try Day12.fewestStepsNaive($0, expansions: expansions) }
                let computed = Version("reference") { try Day12.fewestSteps($0, expansions: expansions) }
                let outcome = computed.outcome(input)
                if outcome == .unsupported {
                    refused += 1
                    continue
                }
                #expect(outcome == drawn.outcome(input), "\(expansions) expansions of\n\(input)")
                if case .answer = outcome { answers += 1 } else { blocked += 1 }
            }
        }
        // The generator must produce every kind of schematic.
        #expect(answers > 200 && blocked > 200 && refused > 50, "\(answers), \(blocked), \(refused)")
    }

    /// Dijkstra answers correctly, only more slowly, with a heap in the wrong order.
    @Test func theHeapPopsInOrder() {
        var random = SeededGenerator(seed: 1)
        for count in 0...40 {
            let steps = (0..<count).map { _ in Int.random(in: 0..<20, using: &random) }
            var heap = Day12.Heap()
            for step in steps { heap.push((step, 0)) }
            #expect((0..<count).compactMap { _ in heap.popMin()?.steps } == steps.sorted())
            #expect(heap.popMin() == nil)
        }
    }

    // MARK: Helpers

    private func expect(
        _ input: String, expansions: Int, _ steps: Int, sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        #expect(
            try Day12.fewestStepsNaive(input, expansions: expansions) == steps, sourceLocation: sourceLocation
        )
        #expect(try Day12.fewestSteps(input, expansions: expansions) == steps, sourceLocation: sourceLocation)
    }

    private func schematic(_ rooms: Description...) -> String { schematic(rooms) }

    private func schematic(_ rooms: [Description]) -> String {
        rooms.map { room in
            (["Room \"\(room.name)\":", ""] + room.recursive + [""] + room.mundane + ["", ""])
                .joined(separator: "\n")
        }.joined()
    }

    /// The way leads straight along the middle row of the map.
    private func corridor(side: Int) -> String {
        func diagram(_ other: Character, _ middle: Character) -> [String] {
            (0..<side).map { String(repeating: $0 == side / 2 ? middle : other, count: side) }
        }
        return schematic(
            ("T", diagram("x", "T"), diagram("#", ".")), ("x", diagram("x", "x"), diagram("#", "#")))
    }

    /// Like the puzzle's: closed rooms on the edges except in the middle of a side. A few edges break
    /// the rule, so that some schematics must be refused.
    private func randomSchematic(using random: inout SeededGenerator) -> String {
        let side = Bool.random(using: &random) ? 3 : 5
        let names = Array("Tabc".prefix(Int.random(in: 1...4, using: &random)))
        let edges = [0, side - 1]

        func diagram(edge: Character, _ cell: () -> Character) -> [String] {
            (0..<side).map { row in
                String(
                    (0..<side).map { column in
                        let isOnEdge = edges.contains(row) || edges.contains(column)
                        let isDoor = row == side / 2 || column == side / 2
                        return isOnEdge && !isDoor && Int.random(in: 0..<50, using: &random) > 0
                            ? edge : cell()
                    })
            }
        }
        var rooms = names.map { name in
            (
                name, diagram(edge: "x") { names.randomElement(using: &random)! },
                diagram(edge: "#") { Int.random(in: 0..<8, using: &random) > 0 ? "." : "#" }
            )
        }
        rooms.append(("x", diagram(edge: "x") { "x" }, diagram(edge: "#") { "#" }))
        return schematic(rooms)
    }
}
