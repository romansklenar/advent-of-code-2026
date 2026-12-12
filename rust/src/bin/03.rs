//! Day 3: Foggy Forest. Algorithm, optimisations and measurements: `docs/day03.md`.

advent_of_code::solution!(3);

/// Parsed map: one bitmask per row (bit `c` of the row = tree in column `c`).
pub struct Forest {
    width: usize,
    height: usize,
    words_per_row: usize,
    /// Row-major, `words_per_row` words per row.
    bits: Vec<u64>,
}

/// Bitmask of the trees in up to 64 cells (bit `i` = cell `i` is `#`), 8 cells at a time (SWAR).
/// `#` is 0x23 and `.` is 0x2E, so the lowest bit of each byte is the tree flag. Multiplying the
/// eight flags (one per byte) by 0x0102_0408_1020_4080 moves flag `i` to bit `56 + i`, so the top
/// byte of the product holds all eight flags.
fn row_mask(cells: &[u8]) -> u64 {
    const LOW_BITS: u64 = 0x0101_0101_0101_0101;
    const GATHER: u64 = 0x0102_0408_1020_4080;
    let mut mask = 0;
    // `as_chunks` splits into fixed-size `[u8; 8]` arrays (known length, no bounds checks) + rest.
    let (groups, rest) = cells.as_chunks::<8>();
    for (group, bytes) in groups.iter().enumerate() {
        let flags = (u64::from_le_bytes(*bytes) & LOW_BITS).wrapping_mul(GATHER) >> 56;
        mask |= flags << (group * 8);
    }
    let done = groups.len() * 8;
    for (i, &cell) in rest.iter().enumerate() {
        mask |= u64::from(cell & 1) << (done + i);
    }
    mask
}

impl Forest {
    /// Parses a rectangular map of `#` (tree) and `.` (ground); ragged rows or any other
    /// character give `None`. Works on whole rows and 64-byte chunks with branch-free loops
    /// (presumably vectorised by the compiler; the generated code was not inspected).
    pub fn parse(input: &str) -> Option<Self> {
        let mut rows = input
            .split('\n')
            .map(|line| line.strip_suffix('\r').unwrap_or(line).as_bytes())
            .filter(|line| !line.is_empty())
            .peekable();
        let width = rows.peek().map_or(0, |row| row.len());
        // Reserve the bitmasks up front (one allocation, no regrowing): the row count follows
        // from the width, assuming one line ending per row.
        let words_per_row = width.div_ceil(64);
        let rows_estimate = input.len() / (width + 1) + 1;
        let mut forest = Self {
            width,
            height: 0,
            words_per_row,
            bits: Vec::with_capacity(rows_estimate * words_per_row),
        };
        for row in rows {
            // Non-short-circuiting count of bad bytes: a loop without early exit can be vectorised.
            let invalid = row.iter().filter(|&&b| b != b'#' && b != b'.').count();
            if row.len() != width || invalid != 0 {
                return None;
            }
            forest.bits.extend(row.chunks(64).map(row_mask));
            forest.height += 1;
        }
        Some(forest)
    }

    /// Writes the tree columns of `row` into `out` (ascending), visiting set bits only:
    /// take the lowest set bit (`trailing_zeros`), then clear it (`rest & (rest - 1)`).
    fn trees_in_row(&self, row: usize, out: &mut Vec<usize>) {
        out.clear();
        for (word, &mask) in self.row(row).iter().enumerate() {
            let mut rest = mask;
            while rest != 0 {
                out.push(word * 64 + rest.trailing_zeros() as usize);
                rest &= rest - 1;
            }
        }
    }

    fn row(&self, row: usize) -> &[u64] {
        &self.bits[row * self.words_per_row..(row + 1) * self.words_per_row]
    }

    fn is_tree(&self, row: usize, col: usize) -> bool {
        self.row(row)[col / 64] >> (col % 64) & 1 == 1
    }
}

/// Straightforward version: every tree is a candidate top-left corner, try every side length
/// and look up the other three corners one by one. O(trees × size).
pub fn count_squares_naive(forest: &Forest) -> u64 {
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
    squares
}

/// Bitset version: for every pair of rows `top` and `top + side`, `both = top & bottom` has a bit
/// for each column with trees in both rows. A square of that side starts at column `c` exactly
/// when bits `c` and `c + side` are both set, so the count is `popcount(both & (both >> side))`.
/// 64 columns are checked per instruction. O(height² × width / 64).
pub fn count_squares(forest: &Forest) -> u64 {
    let height = forest.height;
    let words = forest.words_per_row;
    let mut both = vec![0u64; words];
    let mut squares = 0u64;
    for top in 0..height {
        let top_row = forest.row(top);
        for side in 1..(height - top).min(forest.width) {
            let bottom_row = forest.row(top + side);
            for ((both, &a), &b) in both.iter_mut().zip(top_row).zip(bottom_row) {
                *both = a & b;
            }
            for (i, &word) in both.iter().enumerate() {
                // Bit c of the window = bit (c + side) of `both`, across word boundaries.
                squares += u64::from((word & window(&both, i * 64 + side)).count_ones());
            }
        }
    }
    squares
}

/// Tree-pair version: two trees in the same row at columns `c1 < c2` are the top edge of exactly
/// one candidate square, side `c2 - c1`; it exists when the row `side` below has trees at both
/// `c1` and `c2`. The work is proportional to the number of tree pairs per row, which is small
/// for a sparse map. O(Σ trees_in_row²).
pub fn count_squares_pairs(forest: &Forest) -> u64 {
    let height = forest.height;
    let mut trees = Vec::with_capacity(forest.width); // one buffer, reused for every row
    let mut squares = 0;
    for top in 0..height {
        forest.trees_in_row(top, &mut trees);
        for (i, &left) in trees.iter().enumerate() {
            for &right in &trees[i + 1..] {
                let bottom = top + (right - left);
                if bottom >= height {
                    break; // columns ascend, so every further `right` is even lower
                }
                if forest.is_tree(bottom, left) && forest.is_tree(bottom, right) {
                    squares += 1;
                }
            }
        }
    }
    squares
}

pub fn part_one(input: &str) -> Option<u64> {
    Some(count_squares_pairs(&Forest::parse(input)?))
}

/// Part two, straightforward version. A square at any rotation has four side vectors (each the
/// previous one turned by 90°); exactly one of them, `(a, b)` = (`a` columns right, `b` rows
/// down), has `a ≥ 1` and `b ≥ 0`. Counting each tree `p` with every such vector therefore finds
/// every square exactly once: corners `p`, `p + (a, b)`, `p + (−b, a)` and `p + (a − b, a + b)`
/// (as column, row offsets). O(trees × size²).
pub fn count_rotated_naive(forest: &Forest) -> u64 {
    let (height, width) = (forest.height, forest.width);
    let mut squares = 0;
    for row in 0..height {
        for col in 0..width {
            if !forest.is_tree(row, col) {
                continue;
            }
            // `b ≤ col` keeps the left corner on the map; `a + b < height - row` the bottom one.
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
    squares
}

/// Tree-pair version of part two: for a tree `p` = (`row`, `col`) and a row offset `b`, the
/// trees in row `row + b` right of `col` are exactly the candidate corners `p + (a, b)` with
/// `a ≥ 1`. They are read straight from the row bitmask (set bits only), the scan stops as soon
/// as the square would leave the map, and each candidate needs two bit lookups. The work is
/// proportional to the number of such tree pairs, not to the map area. O(trees²) at worst.
pub fn count_rotated_pairs(forest: &Forest) -> u64 {
    let height = forest.height;
    let mut trees = Vec::with_capacity(forest.width); // one buffer, reused for every row
    let mut squares = 0;
    for row in 0..height {
        forest.trees_in_row(row, &mut trees);
        for &col in &trees {
            for b in 0..=col.min(height - row - 1) {
                // `a < a_end` keeps the bottom corner (row + a + b) on the map.
                let a_end = height - row - b;
                let other = forest.row(row + b);
                let first = col + 1; // a = 1
                'words: for (word, &bits) in other.iter().enumerate().skip(first / 64) {
                    let mut rest = bits;
                    if word == first / 64 {
                        rest &= u64::MAX << (first % 64); // only columns right of `col`
                    }
                    while rest != 0 {
                        let right = word * 64 + rest.trailing_zeros() as usize;
                        rest &= rest - 1;
                        let a = right - col;
                        if a >= a_end {
                            break 'words; // columns ascend, so every further one is too
                        }
                        if forest.is_tree(row + a, col - b)
                            && forest.is_tree(row + a + b, right - b)
                        {
                            squares += 1;
                        }
                    }
                }
            }
        }
    }
    squares
}

/// Bits `start .. start + 64` of the bit string `bits` (bit `i` = bit `i % 64` of word `i / 64`),
/// as one word; bits past the end read as 0.
fn window(bits: &[u64], start: usize) -> u64 {
    let (word, shift) = (start / 64, start % 64);
    let low = bits.get(word).copied().unwrap_or(0);
    if shift == 0 {
        return low;
    }
    let high = bits.get(word + 1).copied().unwrap_or(0);
    low >> shift | high << (64 - shift)
}

/// [`window`] for a line with a zero word after its last bit (`start` below its real bits):
/// two words always exist, so one 128-bit shift replaces the bounds checks and the branch.
fn padded_window(bits: &[u64], start: usize) -> u64 {
    let word = start / 64;
    let pair = u128::from(bits[word + 1]) << 64 | u128::from(bits[word]);
    (pair >> (start % 64)) as u64
}

/// Bitmask version of part two. For a tree `p` = (`row`, `col`) and a row offset `b`, let `a`
/// run over 1, 2, …: the three other corners then walk along straight lines,
/// - `(row + b, col + a)` along row `row + b`,
/// - `(row + a, col − b)` down column `col − b`,
/// - `(row + a + b, col + a − b)` down a diagonal (`row − col` is the same for every `a`).
///
/// With the map stored three times (by rows, by columns and by diagonals, each line one bit
/// string), 64 values of `a` are checked at once: `popcount(row & column & diagonal)`.
/// O(trees × height × ⌈size / 64⌉) plus building the column and diagonal masks.
pub fn count_rotated_masks(forest: &Forest) -> u64 {
    let (height, width) = (forest.height, forest.width);
    // Per column and per diagonal, bit = row, plus one zero word at the end of each line, so
    // `padded_window` can always read two words.
    let words = height.div_ceil(64) + 1;
    let mut columns = vec![0u64; width * words];
    // Diagonal `row − col + width − 1` (0 ..= height + width − 2) holds the cells with that
    // `row − col`.
    let mut diagonals = vec![0u64; (height + width).saturating_sub(1) * words];
    let mut trees = Vec::with_capacity(width);
    for row in 0..height {
        forest.trees_in_row(row, &mut trees);
        for &col in &trees {
            let bit = 1 << (row % 64);
            columns[col * words + row / 64] |= bit;
            diagonals[(row + width - 1 - col) * words + row / 64] |= bit;
        }
    }
    let mut squares = 0;
    for row in 0..height {
        forest.trees_in_row(row, &mut trees);
        for &col in &trees {
            for b in 0..=col.min(height - row - 1) {
                // Valid `a`: 1 ≤ a < a_end (bottom corner on the map, right corner too).
                let a_end = (height - row - b).min(width - col);
                let along_row = forest.row(row + b);
                let column = &columns[(col - b) * words..][..words];
                let diagonal = &diagonals[(row + 2 * b + width - 1 - col) * words..][..words];
                // Bit `k` of each window stands for `a = 1 + offset + k`.
                let mut offset = 0;
                while offset + 1 < a_end {
                    let in_row = window(along_row, col + 1 + offset);
                    if in_row == 0 {
                        offset += 64;
                        continue; // no tree in this stretch of the row: nothing to check
                    }
                    let candidates = in_row
                        & padded_window(column, row + 1 + offset)
                        & padded_window(diagonal, row + b + 1 + offset);
                    let valid = a_end - 1 - offset; // how many `a` are left
                    let keep = if valid >= 64 {
                        u64::MAX
                    } else {
                        (1 << valid) - 1
                    };
                    squares += u64::from((candidates & keep).count_ones());
                    offset += 64;
                }
            }
        }
    }
    squares
}

pub fn part_two(input: &str) -> Option<u64> {
    Some(count_rotated_masks(&Forest::parse(input)?))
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
            let forest = Forest::parse(map).unwrap();
            assert_eq!(count_squares(&forest), expected, "bitset, map:\n{map}");
            assert_eq!(count_squares_naive(&forest), expected, "naive, map:\n{map}");
            assert_eq!(count_squares_pairs(&forest), expected, "pairs, map:\n{map}");
        }
    }

    #[test]
    fn test_bitset_matches_naive_across_word_boundaries() {
        // 130 columns: squares spanning the 64- and 128-bit word boundaries, sides up to 129.
        let size = 130;
        let map: String = (0..size)
            .map(|r| {
                (0..size)
                    .map(|c| if (r * 7 + c * 13) % 5 < 2 { '#' } else { '.' })
                    .collect::<String>()
                    + "\n"
            })
            .collect();
        let forest = Forest::parse(&map).unwrap();
        let expected = count_squares_naive(&forest);
        assert_eq!(count_squares(&forest), expected);
        assert_eq!(count_squares_pairs(&forest), expected);
    }

    #[test]
    fn test_row_mask_matches_cell_by_cell() {
        let row: Vec<u8> = (0..64)
            .map(|i| if i % 3 == 0 || i == 63 { b'#' } else { b'.' })
            .collect();
        for len in [0, 1, 7, 8, 9, 63, 64] {
            let expected = row[..len]
                .iter()
                .enumerate()
                .fold(0u64, |mask, (i, &b)| mask | u64::from(b == b'#') << i);
            assert_eq!(row_mask(&row[..len]), expected, "len {len}");
        }
    }

    #[test]
    fn test_parse_rejects_bad_maps() {
        assert!(Forest::parse("#.\n#").is_none()); // ragged rows
        assert!(Forest::parse("#.\n#..").is_none()); // longer row
        assert!(Forest::parse("#x\n..").is_none()); // unknown cell
        assert_eq!(part_one("#.#\r\n...\r\n#.#\r\n"), Some(1)); // Windows line endings
        assert_eq!(part_one(""), Some(0));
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
            let forest = Forest::parse(map).unwrap();
            assert_eq!(count_rotated_naive(&forest), expected, "naive, map:\n{map}");
            assert_eq!(count_rotated_pairs(&forest), expected, "pairs, map:\n{map}");
            assert_eq!(count_rotated_masks(&forest), expected, "masks, map:\n{map}");
        }
    }

    #[test]
    fn test_part_two_full_grid_formula() {
        // A full n × n map has n²(n² − 1) / 12 squares at any rotation (196 for n = 7, as in
        // the puzzle statement; the formula is checked against that example above).
        for n in 1..=12u64 {
            let map = generated_map(n as usize, n as usize, 100);
            let forest = Forest::parse(&map).unwrap();
            let expected = n * n * (n * n - 1) / 12;
            assert_eq!(count_rotated_naive(&forest), expected, "naive, n = {n}");
            assert_eq!(count_rotated_pairs(&forest), expected, "pairs, n = {n}");
            assert_eq!(count_rotated_masks(&forest), expected, "masks, n = {n}");
        }
    }

    #[test]
    fn test_part_two_fast_versions_match_naive_on_generated_maps() {
        // Rectangular maps (tall and wide, some over 64 and 128 columns) catch swapped bounds;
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
            // Both sides over 128: squares with `a ≥ 65` use a second 64-bit window.
            (135, 130, 5),
        ] {
            let map = generated_map(rows, cols, density);
            let forest = Forest::parse(&map).unwrap();
            let expected = count_rotated_naive(&forest);
            let label = format!("{rows} × {cols}, {density} %");
            assert_eq!(count_rotated_pairs(&forest), expected, "pairs, {label}");
            assert_eq!(count_rotated_masks(&forest), expected, "masks, {label}");
            // Axis-aligned squares are a subset of all squares.
            assert!(expected >= count_squares_naive(&forest), "{rows} × {cols}");
        }
        assert_eq!(part_two(""), Some(0));
        assert_eq!(part_two("#x"), None);
    }
}
