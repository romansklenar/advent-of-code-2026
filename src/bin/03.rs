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

    fn height(&self) -> usize {
        self.height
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
    let (height, width) = (forest.height(), forest.width);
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
    let height = forest.height();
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
            let (word_shift, bit_shift) = (side / 64, side % 64);
            for i in 0..words {
                // Bit c of `shifted` = bit (c + side) of `both`, across word boundaries.
                let low = both.get(i + word_shift).copied().unwrap_or(0);
                let high = both.get(i + word_shift + 1).copied().unwrap_or(0);
                let shifted = if bit_shift == 0 {
                    low
                } else {
                    low >> bit_shift | high << (64 - bit_shift)
                };
                squares += u64::from((both[i] & shifted).count_ones());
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
    let height = forest.height();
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

pub fn part_two(_input: &str) -> Option<u64> {
    None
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

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
