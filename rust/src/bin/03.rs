//! Day 3: Foggy Forest. Algorithm and measurements: `docs/day03.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): a `bool` grid plus
//! the sorted tree columns of each row, and pairs of trees as one distinguished side of a square
//! (only pairs in the same row for part one), pruned where the square would leave the map.

advent_of_code::solution!(3);

/// Parsed map: a row-major `bool` grid (`true` = tree) and the tree columns of each row.
pub struct Forest {
    width: usize,
    height: usize,
    grid: Vec<bool>,
    /// `trees_by_row[r]`: the columns of the trees in row `r`, ascending.
    trees_by_row: Vec<Vec<usize>>,
}

impl Forest {
    /// Rows of `#` and `.` separated by whitespace (so `\r\n` and blank lines need no care). All
    /// rows must be equally long and contain only `#` and `.`; an empty input has no map and so
    /// no answer. Both are `None`.
    pub fn parse(input: &str) -> Option<Self> {
        let rows: Vec<&[u8]> = input.split_whitespace().map(str::as_bytes).collect();
        let width = rows.first()?.len();
        let mut forest = Self {
            width,
            height: rows.len(),
            grid: Vec::with_capacity(width * rows.len()),
            trees_by_row: Vec::with_capacity(rows.len()),
        };
        for row in rows {
            if row.len() != width {
                return None;
            }
            let mut trees = Vec::new();
            for (col, &cell) in row.iter().enumerate() {
                match cell {
                    b'#' => trees.push(col),
                    b'.' => {}
                    _ => return None,
                }
                forest.grid.push(cell == b'#');
            }
            forest.trees_by_row.push(trees);
        }
        Some(forest)
    }

    /// Is there a tree at (`row`, `col`)? Off the map is no tree.
    fn is_tree(&self, row: usize, col: usize) -> bool {
        row < self.height && col < self.width && self.grid[row * self.width + col]
    }

    /// Counts the squares with a tree in each corner whose distinguished side drops by at most
    /// `max_down` rows.
    ///
    /// Walking round a square, its sides as (right, down) steps are `(a, b)`, `(-b, a)`,
    /// `(-a, -b)` and `(b, -a)`, each the previous turned by 90°. Exactly one of them has
    /// `a >= 1` and `b >= 0`, so counting a square only from that side counts it once. From that
    /// side's first corner (`row`, `col`) the other corners are (`row + b`, `col + a`),
    /// (`row + a`, `col - b`) and (`row + a + b`, `col + a - b`). So every tree is paired with
    /// the trees to its right in each row `b = 0, 1, …` below it, and the other two corners are
    /// looked up in the grid. Axis-aligned squares are those with `b = 0`. `b <= col` keeps the
    /// left corner on the map, and as the candidates come in column order, the first one whose
    /// square leaves the map at the bottom ends the row. O(Σ pairs) instead of O(trees × size²).
    fn count_squares(&self, max_down: usize) -> u64 {
        let mut squares = 0;
        for (row, trees) in self.trees_by_row.iter().enumerate() {
            for &col in trees {
                let max_b = max_down.min(col).min(self.height - 1 - row);
                for b in 0..=max_b {
                    for &end_col in &self.trees_by_row[row + b] {
                        if end_col <= col {
                            continue;
                        }
                        let a = end_col - col;
                        if row + a + b >= self.height {
                            break;
                        }
                        if self.is_tree(row + a, col - b) && self.is_tree(row + a + b, end_col - b)
                        {
                            squares += 1;
                        }
                    }
                }
            }
        }
        squares
    }
}

/// Axis-aligned squares: pairs of trees within a row.
pub fn part_one(input: &str) -> Option<u64> {
    Some(Forest::parse(input)?.count_squares(0))
}

/// Squares at any rotation: pairs of trees in a row at or below.
pub fn part_two(input: &str) -> Option<u64> {
    let forest = Forest::parse(input)?;
    Some(forest.count_squares(forest.height))
}

/// Straightforward version of part one, kept as the test oracle: every tree is a candidate
/// top-left corner; try every side length and look up the other three corners. O(trees × size).
pub fn part_one_naive(input: &str) -> Option<u64> {
    let forest = Forest::parse(input)?;
    let (height, width) = (forest.height, forest.width);
    let mut squares = 0;
    for row in 0..height {
        for col in 0..width {
            if !forest.is_tree(row, col) {
                continue;
            }
            for side in 1..(height - row).min(width - col) {
                if forest.is_tree(row, col + side)
                    && forest.is_tree(row + side, col)
                    && forest.is_tree(row + side, col + side)
                {
                    squares += 1;
                }
            }
        }
    }
    Some(squares)
}

/// Straightforward version of part two, kept as the test oracle: every tree with every side
/// vector `(a, b)`, `a >= 1`, `b >= 0`, that keeps the square on the map (see
/// [`Forest::count_squares`] for why this counts each square once). O(trees × size²).
pub fn part_two_naive(input: &str) -> Option<u64> {
    let forest = Forest::parse(input)?;
    let (height, width) = (forest.height, forest.width);
    let mut squares = 0;
    for row in 0..height {
        for col in 0..width {
            if !forest.is_tree(row, col) {
                continue;
            }
            for b in 0..=col.min(height - row - 1) {
                for a in 1..(height - row - b).min(width - col) {
                    if forest.is_tree(row + b, col + a)
                        && forest.is_tree(row + a, col - b)
                        && forest.is_tree(row + a + b, col + a - b)
                    {
                        squares += 1;
                    }
                }
            }
        }
    }
    Some(squares)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Small maps from the puzzle statement, with their square counts.
    const EXAMPLES: [(&str, u64); 10] = [
        ("#...#\n.....\n.....\n.....\n#...#", 1),
        (".#..#\n.....\n.....\n.#..#\n.....", 1),
        (".....\n.....\n.##..\n.##..\n.....", 1),
        ("#.###\n.##.#\n##.##\n.#.#.\n.##.#", 1),
        ("#..#\n.##.\n.##.\n#..#", 2),
        ("#...#\n.....\n..#.#\n.....\n#.#.#", 2),
        (
            "#...#..\n.......\n..#...#\n.......\n#...#..\n.......\n..#...#",
            2,
        ),
        (".##..\n.##.#\n.....\n#.##.\n..##.", 2),
        ("#.#.#\n.....\n#.#.#\n.....\n#.#.#", 5),
        ("#####\n#####\n#####\n#####\n#####", 30),
    ];

    #[test]
    fn test_part_one() {
        let result = part_one(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, Some(5));
    }

    #[test]
    fn test_part_one_all_examples() {
        for (map, expected) in EXAMPLES {
            assert_eq!(part_one(map), Some(expected), "reference, map:\n{map}");
            assert_eq!(part_one_naive(map), Some(expected), "naive, map:\n{map}");
        }
    }

    #[test]
    fn test_parse_rejects_bad_maps() {
        for bad in ["#.\n#", "#.\n#..", "#x\n..", "", " \n\n"] {
            // Ragged rows, an unknown cell, no map at all.
            for solve in [part_one, part_one_naive, part_two, part_two_naive] {
                assert_eq!(solve(bad), None, "{bad:?}");
            }
        }
        assert_eq!(part_one("#.#\r\n...\r\n#.#\r\n"), Some(1)); // Windows line endings
        assert_eq!(part_one("...\n..."), Some(0)); // a map without trees
    }

    /// Part-two maps from the puzzle statement (squares at any rotation), with their counts.
    const EXAMPLES_PART_TWO: [(&str, u64); 8] = [
        ("#...#\n.....\n.....\n.....\n#...#", 1),
        (".#...\n....#\n.....\n#....\n...#.", 1),
        ("..#..\n.....\n#...#\n.....\n..#..", 1),
        (
            "....#..\n.......\n#......\n.......\n......#\n.......\n..#....",
            1,
        ),
        (
            "#..#..#\n.......\n.......\n#..#..#\n.......\n.......\n#..#..#",
            6,
        ),
        (
            "..#....\n....#..\n.#....#\n...#...\n#....#.\n..#....\n....#..",
            6,
        ),
        ("#.###\n.##.#\n##.##\n.#.#.\n.##.#", 5),
        (
            "#######\n#######\n#######\n#######\n#######\n#######\n#######",
            196,
        ),
    ];

    /// Map with `rows` × `cols` cells and a pseudo-random pattern (about `density` % trees).
    fn generated_map(rows: usize, cols: usize, density: usize) -> String {
        (0..rows)
            .map(|r| {
                (0..cols)
                    .map(|c| {
                        if (r * 31 + c * 17 + r * c * 7) % 100 < density {
                            '#'
                        } else {
                            '.'
                        }
                    })
                    .collect::<String>()
                    + "\n"
            })
            .collect()
    }

    #[test]
    fn test_part_two() {
        // The 5 × 5 example is a 3 × 3 lattice of trees: 4 small + 1 large axis-aligned square
        // and 1 tilted one (the "diamond" through the edge midpoints) = 6 (worked out by hand).
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, Some(6));
    }

    #[test]
    fn test_part_two_all_examples() {
        for (map, expected) in EXAMPLES_PART_TWO {
            assert_eq!(part_two(map), Some(expected), "reference, map:\n{map}");
            assert_eq!(part_two_naive(map), Some(expected), "naive, map:\n{map}");
        }
    }

    #[test]
    fn test_part_two_full_grid_formula() {
        // A full n × n map has n²(n² − 1) / 12 squares at any rotation (196 for n = 7, as in
        // the puzzle statement; the formula is checked against that example above).
        for n in 1..=12u64 {
            let map = generated_map(n as usize, n as usize, 100);
            let expected = n * n * (n * n - 1) / 12;
            assert_eq!(part_two(&map), Some(expected), "reference, n = {n}");
            assert_eq!(part_two_naive(&map), Some(expected), "naive, n = {n}");
        }
    }

    #[test]
    fn test_reference_matches_naive_on_generated_maps() {
        // Rectangular maps (tall and wide) catch swapped bounds;
        // a single row or column has no squares at all.
        for (rows, cols, density) in [
            (1, 1, 100),
            (1, 70, 100),
            (70, 1, 100),
            (2, 2, 100),
            (25, 130, 30),
            (90, 30, 30),
            (30, 90, 30),
            (20, 200, 60),
            (66, 66, 10),
            (135, 130, 5),
        ] {
            let map = generated_map(rows, cols, density);
            let label = format!("{rows} × {cols}, {density} %");
            let expected = part_two_naive(&map);
            assert_eq!(part_two(&map), expected, "{label}");
            assert_eq!(part_one(&map), part_one_naive(&map), "{label}");
            // Axis-aligned squares are a subset of all squares.
            assert!(expected >= part_one_naive(&map), "{label}");
        }
    }
}
