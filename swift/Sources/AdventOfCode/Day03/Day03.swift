enum Day03 {
    static let day = Day(
        3,
        parts: [
            Part(naive: partOneNaive, reference: partOne),
            Part(naive: partTwoNaive, reference: partTwo),
        ])

    // MARK: Reference: pair the trees along one side of a square, look up its other two corners

    static func partOne(_ input: String) throws -> Int { try Forest(input).countSquares(maxDown: 0) }

    static func partTwo(_ input: String) throws -> Int {
        let forest = try Forest(input)
        return forest.countSquares(maxDown: forest.height)
    }

    // MARK: Naive: look at the four corners of every square that fits on the map

    static func partOneNaive(_ input: String) throws -> Int { try countSquaresNaive(input, rotated: false) }
    static func partTwoNaive(_ input: String) throws -> Int { try countSquaresNaive(input, rotated: true) }

    /// A square has one corner on each side of its upright bounding box, `offset` cells along it.
    private static func countSquaresNaive(_ input: String, rotated: Bool) throws -> Int {
        let forest = try Forest(input)
        var squares = 0
        for top in 0..<forest.height {
            for left in 0..<forest.width {
                for side in 1..<min(forest.height - top, forest.width - left) {
                    for offset in 0..<(rotated ? side : 1)
                    where forest.hasTree(top, left + offset)
                        && forest.hasTree(top + offset, left + side)
                        && forest.hasTree(top + side, left + side - offset)
                        && forest.hasTree(top + side - offset, left)
                    {
                        squares += 1
                    }
                }
            }
        }
        return squares
    }
}

extension Day03 {
    struct Forest {
        let width: Int
        var height: Int { treeColumns.count }
        /// Row by row, whether each cell has a tree.
        private let cells: [Bool]
        /// For each row, the columns of its trees in increasing order.
        private let treeColumns: [[Int]]

        init(_ input: String) throws {
            // Copied into an array first: going through a String's bytes one by one is slower.
            let rows = Array(input.utf8).split { $0 <= UInt8(ascii: " ") }
            guard let first = rows.first else { throw AoCError.noAnswer }
            let width = first.count
            // Checked before `cells` is reserved, so that a ragged map cannot ask for too much memory.
            guard rows.allSatisfy({ $0.count == width }) else {
                throw AoCError.malformed("rows of different lengths")
            }
            var cells: [Bool] = []
            cells.reserveCapacity(rows.count * width)
            treeColumns = try rows.map { row in
                var columns: [Int] = []
                for (column, cell) in row.enumerated() {
                    switch cell {
                    case UInt8(ascii: "#"):
                        columns.append(column)
                        cells.append(true)
                    case UInt8(ascii: "."):
                        cells.append(false)
                    default:
                        throw AoCError.malformed("a cell that is neither a tree nor ground")
                    }
                }
                return columns
            }
            self.width = width
            self.cells = cells
        }

        /// The cell must be on the map: a column outside it would read a neighbouring row.
        func hasTree(_ row: Int, _ column: Int) -> Bool { cells[row * width + column] }

        /// Walking round a square, each side is the previous one turned by 90°, so exactly one side
        /// goes `right` ≥ 1 and `down` ≥ 0. Finding a square only from that side counts it once.
        /// `maxDown: 0` leaves the squares parallel to the map.
        func countSquares(maxDown: Int) -> Int {
            var squares = 0
            for (row, columns) in treeColumns.enumerated() {
                for column in columns {
                    // The other corners are `down` to the left and `right` below: keep them on the map.
                    for down in 0...min(maxDown, column, height - 1 - row) {
                        let maxRight = height - 1 - row - down
                        for end in treeColumns[row + down] where end > column {
                            let right = end - column
                            if right > maxRight { break }
                            if hasTree(row + right, column - down) && hasTree(row + down + right, end - down)
                            {
                                squares += 1
                            }
                        }
                    }
                }
            }
            return squares
        }
    }
}
