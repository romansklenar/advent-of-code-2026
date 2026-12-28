enum Day02 {
    static let day = Day(
        2,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ],
        examples: [0, 2])

    /// The colours in the order the waypoints repeat. Everywhere else a colour is its index here, so
    /// the robot starts at colour 0, red.
    private static let colours = Array("roygbv".utf8)

    // MARK: Reference

    /// Sums the distances between consecutive instructions.
    static func partOne(_ input: String) throws -> Int {
        var total = 0
        var current = 0
        for colour in try parse(input) {
            total = try total.adding(distance(from: current, to: colour))
            current = colour
        }
        return total
    }

    /// The furthest waypoint has the robot's own colour, the next furthest the colour just behind. So
    /// the robot uses up red, then violet, blue and so on back to the lowest colour in the program.
    /// Every move is a whole lap of 6, except that the steps back from red shorten the trip by as
    /// many waypoints as there are from that lowest colour up to the next red.
    static func partTwo(_ input: String) throws -> Int {
        var counts = [Int](repeating: 0, count: colours.count)
        for colour in try parse(input) { counts[colour] += 1 }

        let laps = try counts.reduce(0, +).multiplied(by: colours.count)
        guard let lowest = counts.indices.dropFirst().first(where: { counts[$0] > 0 }) else { return laps }
        return laps - (colours.count - lowest)
    }

    // MARK: Naive: walk every waypoint; try every remaining instruction before each move

    static func partOneNaive(_ input: String) throws -> Int {
        var position = 0
        for colour in try parse(input) {
            repeat { position += 1 } while position % colours.count != colour
        }
        return position
    }

    /// Quadratic, so it refuses long programs.
    static let naiveLimit = 10_000

    static func partTwoNaive(_ input: String) throws -> Int {
        var remaining = try parse(input)
        guard remaining.count <= naiveLimit else {
            throw AoCError.unsupported("more than \(naiveLimit) instructions")
        }
        var total = 0
        var current = 0
        while let next = remaining.indices.max(by: {
            distance(from: current, to: remaining[$0]) < distance(from: current, to: remaining[$1])
        }) {
            let colour = remaining.remove(at: next)
            total += distance(from: current, to: colour)
            current = colour
        }
        return total
    }

    // MARK: Shared

    /// From 1 to 6: a move to the robot's own colour is a whole lap.
    private static func distance(from: Int, to: Int) -> Int {
        (to - from + colours.count - 1) % colours.count + 1
    }

    private static func parse(_ input: String) throws -> [Int] {
        var program: [Int] = []
        for byte in input.utf8 {
            if let colour = colours.firstIndex(of: byte) {
                program.append(colour)
            } else if !whitespace.contains(byte) {
                throw AoCError.malformed("not a colour: byte \(byte)")
            }
        }
        return program
    }

    /// Skipped anywhere in the program, as in every port.
    private static let whitespace = Array(" \t\n\r\u{C}".utf8)
}
