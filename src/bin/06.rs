//! Day 6: Obscured Airfield. Algorithm, optimisations and measurements: `docs/day06.md`.

use std::collections::{HashMap, VecDeque};

advent_of_code::solution!(6);

/// Undirected graph of lights, nodes renumbered 0..n; `ids[node]` is the original light ID.
pub struct Lights {
    ids: Vec<u64>,
    neighbours: Vec<Vec<usize>>,
}

impl Lights {
    /// Parses lines `ID-ID,ID,...` (the list may be empty); every connection goes both ways.
    pub fn parse(input: &str) -> Option<Self> {
        let mut index: HashMap<u64, usize> = HashMap::new();
        let mut lights = Self {
            ids: Vec::new(),
            neighbours: Vec::new(),
        };
        let mut node = |id: u64, lights: &mut Self| {
            *index.entry(id).or_insert_with(|| {
                lights.ids.push(id);
                lights.neighbours.push(Vec::new());
                lights.ids.len() - 1
            })
        };
        for line in input.lines().map(str::trim).filter(|l| !l.is_empty()) {
            let (light, others) = line.split_once('-')?;
            let a = node(light.parse().ok()?, &mut lights);
            for other in others.split(',').filter(|s| !s.is_empty()) {
                let b = node(other.trim().parse().ok()?, &mut lights);
                if !lights.neighbours[a].contains(&b) {
                    lights.neighbours[a].push(b);
                    lights.neighbours[b].push(a);
                }
            }
        }
        Some(lights)
    }

    /// Breadth-first distances (in wires) from `start` to every node.
    fn distances(&self, start: usize) -> Vec<usize> {
        let mut dist = vec![usize::MAX; self.ids.len()];
        dist[start] = 0;
        let mut queue = VecDeque::from([start]);
        while let Some(node) = queue.pop_front() {
            for &next in &self.neighbours[node] {
                if dist[next] == usize::MAX {
                    dist[next] = dist[node] + 1;
                    queue.push_back(next);
                }
            }
        }
        dist
    }
}

/// First, straightforward version (reference for tests and the benchmark).
pub fn part_one_naive(input: &str) -> Option<u64> {
    middle_naive(&Lights::parse(input)?)
}

/// In a square grid the four corners are the only lights with two wires. The middle light is
/// the one node at the same distance from all four corners (for an odd side length).
pub fn middle_naive(lights: &Lights) -> Option<u64> {
    let corners: Vec<usize> = (0..lights.ids.len())
        .filter(|&n| lights.neighbours[n].len() == 2)
        .collect();
    if corners.len() != 4 {
        return None;
    }
    let from_corners: Vec<Vec<usize>> = corners.iter().map(|&c| lights.distances(c)).collect();
    let mut middle = (0..lights.ids.len()).filter(|&n| {
        let d = from_corners[0][n];
        d != usize::MAX && from_corners.iter().all(|dist| dist[n] == d)
    });
    let found = middle.next()?;
    // Exactly one such light, otherwise the grid is not an odd-sized square.
    middle.next().is_none().then_some(lights.ids[found])
}

/// Marks "no light": a free slot in [`DenseIndex`], an unused wire slot, no previous light.
const NONE: u32 = u32::MAX;

/// Largest ID that [`DenseIndex`] stores in a plain `Vec`; a larger one switches to a `HashMap`.
const DENSE_LIMIT: u64 = 1 << 20;

/// Why [`Grid::parse_with`] gave up.
enum ParseError {
    /// Not a list of lights, or not a grid (a light with more than four wires, a wire to itself).
    Invalid,
    /// An ID too large for [`DenseIndex`]: retry with a `HashMap`.
    TooLarge,
}

/// Maps a light ID to its node number 0..n.
trait NodeIndex {
    /// The node of `id`; an unseen `id` gets `fresh` (and the caller adds that node).
    fn node(&mut self, id: u64, fresh: u32) -> Result<u32, ParseError>;
    /// Room for about `lights` lights.
    fn reserve(&mut self, lights: usize);
}

/// IDs are small numbers (here 1..=2026 for 1681 lights), so `index[id]` is a direct lookup
/// with no hashing; IDs that never occur stay `NONE`.
#[derive(Default)]
struct DenseIndex(Vec<u32>);

impl NodeIndex for DenseIndex {
    fn node(&mut self, id: u64, fresh: u32) -> Result<u32, ParseError> {
        if id > DENSE_LIMIT {
            return Err(ParseError::TooLarge);
        }
        let id = id as usize;
        if id >= self.0.len() {
            self.0.resize((id + 1).max(2 * self.0.len()), NONE);
        }
        let slot = &mut self.0[id];
        if *slot == NONE {
            *slot = fresh;
        }
        Ok(*slot)
    }

    fn reserve(&mut self, lights: usize) {
        self.0.resize(lights, NONE);
    }
}

/// Fallback for arbitrary IDs.
impl NodeIndex for HashMap<u64, u32> {
    fn node(&mut self, id: u64, fresh: u32) -> Result<u32, ParseError> {
        Ok(*self.entry(id).or_insert(fresh))
    }

    fn reserve(&mut self, lights: usize) {
        HashMap::reserve(self, lights);
    }
}

/// Reads the decimal number starting at `bytes[start]`; returns it and the index after it.
fn read_number(bytes: &[u8], start: usize) -> Result<(u64, usize), ParseError> {
    let mut value: u64 = 0;
    let mut pos = start;
    while let Some(&byte) = bytes.get(pos) {
        // Bytes below `0` wrap around to large values, so one comparison checks both ends.
        let digit = byte.wrapping_sub(b'0');
        if digit > 9 {
            break;
        }
        value = value
            .checked_mul(10)
            .and_then(|v| v.checked_add(u64::from(digit)))
            .ok_or(ParseError::Invalid)?;
        pos += 1;
    }
    if pos == start {
        return Err(ParseError::Invalid);
    }
    Ok((value, pos))
}

/// Grid of lights for the fast path: every light has at most four wires, so the adjacency
/// lists are fixed `[u32; 4]` arrays in one flat `Vec` (no `Vec` per light).
pub struct Grid {
    ids: Vec<u64>,
    neighbours: Vec<[u32; 4]>,
    degree: Vec<u8>,
}

impl Grid {
    /// Parses the same format as [`Lights::parse`], byte by byte. `None` also when a light has
    /// more than four wires (not a grid). Unlike [`Lights::parse`] it does not skip a repeated
    /// wire (each wire is listed once in the input) and does not accept spaces around IDs.
    /// Small IDs use [`DenseIndex`], larger ones a `HashMap`.
    pub fn parse(input: &str) -> Option<Self> {
        match Self::parse_with(input, DenseIndex::default()) {
            Ok(grid) => Some(grid),
            Err(ParseError::TooLarge) => Self::parse_with(input, HashMap::new()).ok(),
            Err(ParseError::Invalid) => None,
        }
    }

    fn parse_with(input: &str, mut index: impl NodeIndex) -> Result<Self, ParseError> {
        let bytes = input.as_bytes();
        // About 12 input bytes per light (ID, dash, wire IDs and commas, newline).
        let estimate = bytes.len() / 12 + 1;
        let mut grid = Self {
            ids: Vec::with_capacity(estimate),
            neighbours: Vec::with_capacity(estimate),
            degree: Vec::with_capacity(estimate),
        };
        index.reserve(2 * estimate);
        let mut pos = 0;
        while pos < bytes.len() {
            if matches!(bytes[pos], b'\n' | b'\r') {
                pos += 1;
                continue;
            }
            // `ID-` starts a line ...
            let (id, end) = read_number(bytes, pos)?;
            if bytes.get(end) != Some(&b'-') {
                return Err(ParseError::Invalid);
            }
            let light = grid.node(&mut index, id)?;
            pos = end + 1;
            // ... followed by a comma-separated (possibly empty) list of IDs.
            while let Some(&byte) = bytes.get(pos) {
                match byte {
                    b'\n' | b'\r' => break,
                    b',' => pos += 1,
                    _ => {
                        let (id, end) = read_number(bytes, pos)?;
                        let other = grid.node(&mut index, id)?;
                        grid.connect(light, other)?;
                        pos = end;
                    }
                }
            }
        }
        Ok(grid)
    }

    fn node(&mut self, index: &mut impl NodeIndex, id: u64) -> Result<u32, ParseError> {
        let fresh = self.ids.len() as u32;
        let node = index.node(id, fresh)?;
        if node == fresh {
            self.ids.push(id);
            self.neighbours.push([NONE; 4]);
            self.degree.push(0);
        }
        Ok(node)
    }

    /// Adds the wire `a`–`b` in both directions.
    fn connect(&mut self, a: u32, b: u32) -> Result<(), ParseError> {
        let (a, b) = (a as usize, b as usize);
        if a == b || self.degree[a] == 4 || self.degree[b] == 4 {
            return Err(ParseError::Invalid);
        }
        self.neighbours[a][usize::from(self.degree[a])] = b as u32;
        self.degree[a] += 1;
        self.neighbours[b][usize::from(self.degree[b])] = a as u32;
        self.degree[b] += 1;
        Ok(())
    }

    fn wires(&self, node: u32) -> &[u32] {
        let node = node as usize;
        &self.neighbours[node][..usize::from(self.degree[node])]
    }

    /// Side length `n` of an odd square grid (`n * n` lights, `n >= 3`) and one of its four
    /// corners (the only lights with two wires).
    fn side_and_corner(&self) -> Option<(usize, u32)> {
        let count = self.ids.len();
        let side = count.isqrt();
        if side * side != count || side.is_multiple_of(2) || side < 3 {
            return None;
        }
        let mut corners = (0..count).filter(|&node| self.degree[node] == 2);
        let corner = corners.next()?;
        (corners.count() == 3).then_some((side, corner as u32))
    }

    /// One step along a diagonal of the grid: from `here`, having come from `prev` (the previous
    /// light on the diagonal, or `NONE` at a corner). The two lights that lead away from `prev`
    /// (neighbours of `here` that are not neighbours of `prev`) share exactly one neighbour
    /// besides `here`: the next light on the diagonal.
    fn diagonal_step(&self, prev: u32, here: u32) -> Option<u32> {
        let back = if prev == NONE { &[] } else { self.wires(prev) };
        let mut ahead = self.wires(here).iter().filter(|n| !back.contains(n));
        let (a, b) = (*ahead.next()?, *ahead.next()?);
        if ahead.next().is_some() {
            return None;
        }
        let b_wires = self.wires(b);
        self.wires(a)
            .iter()
            .copied()
            .find(|&n| n != here && b_wires.contains(&n))
    }
}

/// Walks the diagonal from one corner. After `n - 1` steps it must reach a corner again
/// (otherwise the grid is not square, e.g. 3×27 also has 81 = 9² lights); the light after
/// `(n - 1) / 2` steps is the middle.
pub fn middle(grid: &Grid) -> Option<u64> {
    let (side, corner) = grid.side_and_corner()?;
    let (mut prev, mut here) = (NONE, corner);
    let mut middle = NONE;
    for step in 1..side {
        (prev, here) = (here, grid.diagonal_step(prev, here)?);
        if step == side / 2 {
            middle = here;
        }
    }
    (grid.degree[here as usize] == 2).then(|| grid.ids[middle as usize])
}

/// Byte-level parser into a flat grid, then a walk along the diagonal (see [`middle`]).
pub fn part_one(input: &str) -> Option<u64> {
    middle(&Grid::parse(input)?)
}

pub fn part_two(_input: &str) -> Option<u64> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_part_one() {
        let result = part_one(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, Some(6));
    }

    #[test]
    fn test_part_one_5x5() {
        // IDs 1..=25 row by row, wires listed only once (from the lower ID).
        let mut lines = Vec::new();
        for id in 1..=25u64 {
            let mut others = Vec::new();
            if id % 5 != 0 {
                others.push((id + 1).to_string());
            }
            if id <= 20 {
                others.push((id + 5).to_string());
            }
            lines.push(format!("{id}-{}", others.join(",")));
        }
        assert_eq!(part_one(&lines.join("\n")), Some(13));
    }

    #[test]
    fn test_part_one_rejects_even_grid() {
        assert_eq!(part_one("1-2,3\n4-2,3"), None); // 2x2: no single middle light
    }

    /// Small deterministic xorshift generator (no `rand` dependency in this project).
    struct Rng(u64);

    impl Rng {
        fn next(&mut self) -> u64 {
            self.0 ^= self.0 << 13;
            self.0 ^= self.0 >> 7;
            self.0 ^= self.0 << 17;
            self.0
        }

        fn below(&mut self, n: usize) -> usize {
            (self.next() % n as u64) as usize
        }

        fn shuffle<T>(&mut self, items: &mut [T]) {
            for i in (1..items.len()).rev() {
                items.swap(i, self.below(i + 1));
            }
        }
    }

    /// A `width` × `height` grid with distinct random IDs (gaps between them, all
    /// `>= min_id`), every wire listed once from a random end, lines in random order. Returns
    /// the input and the ID of the light in the middle (row `height / 2`, column `width / 2`).
    fn generate(width: usize, height: usize, min_id: u64, seed: u64) -> (String, u64) {
        let mut rng = Rng(seed);
        let mut ids: Vec<u64> = (0..width * height)
            .map(|i| min_id + 3 * i as u64 + rng.next() % 3)
            .collect();
        rng.shuffle(&mut ids);
        let id = |row: usize, col: usize| ids[row * width + col];
        let mut lists: HashMap<u64, Vec<u64>> = HashMap::new();
        for row in 0..height {
            for col in 0..width {
                let mut wire = |a: u64, b: u64| {
                    let (from, to) = if rng.next().is_multiple_of(2) {
                        (a, b)
                    } else {
                        (b, a)
                    };
                    lists.entry(from).or_default().push(to);
                };
                if col + 1 < width {
                    wire(id(row, col), id(row, col + 1));
                }
                if row + 1 < height {
                    wire(id(row, col), id(row + 1, col));
                }
            }
        }
        let mut lines: Vec<String> = lists
            .iter()
            .map(|(light, others)| {
                let others: Vec<String> = others.iter().map(u64::to_string).collect();
                format!("{light}-{}", others.join(","))
            })
            .collect();
        lines.sort(); // `HashMap` order differs between runs; sort first to stay deterministic
        rng.shuffle(&mut lines);
        (lines.join("\n"), id(height / 2, width / 2))
    }

    #[test]
    fn test_part_one_matches_naive_on_generated_grids() {
        for (seed, side) in [3, 5, 7, 9, 15, 41].into_iter().enumerate() {
            // Small IDs use the dense index, IDs above `DENSE_LIMIT` the `HashMap` fallback.
            for min_id in [1, DENSE_LIMIT, 1 << 40] {
                let (input, expected) = generate(side, side, min_id, seed as u64 + 1);
                assert_eq!(part_one_naive(&input), Some(expected), "{side}x{side}");
                assert_eq!(
                    part_one(&input),
                    Some(expected),
                    "{side}x{side}, min ID {min_id}"
                );
            }
        }
    }

    #[test]
    fn test_part_one_rejects_even_and_non_square_grids() {
        for (width, height) in [(2, 2), (4, 4), (6, 6), (1, 9)] {
            let (input, _) = generate(width, height, 1, 7);
            assert_eq!(part_one(&input), None, "{width}x{height}");
            assert_eq!(part_one_naive(&input), None, "{width}x{height}");
        }
        // Odd rectangles: the naive version finds the middle of the rectangle (it is the same
        // distance from all four corners), the fast one rejects them. 3×27 has 81 = 9² lights,
        // so only the diagonal walk (which does not reach a corner) catches it.
        for (width, height) in [(5, 3), (27, 3)] {
            let (input, middle) = generate(width, height, 1, 7);
            assert_eq!(part_one_naive(&input), Some(middle), "{width}x{height}");
            assert_eq!(part_one(&input), None, "{width}x{height}");
        }
    }

    #[test]
    fn test_part_one_rejects_malformed_input() {
        for input in [
            "",
            "1-",                     // a single light, no corners
            "1-2-3",                  // second dash
            "1,2",                    // no dash
            "x-1",                    // not a number
            "1-2,x",                  // not a number in the list
            "99999999999999999999-1", // does not fit `u64`
            "1-1",                    // wire to itself
            "1-2,3,4,5,6",            // five wires: not a grid
        ] {
            assert_eq!(part_one(input), None, "{input:?}");
        }
    }

    #[test]
    fn test_part_one_line_endings_and_empty_items() {
        let example = advent_of_code::template::read_file("examples", DAY);
        let crlf = format!("\r\n{}\r\n\r\n", example.trim().replace('\n', "\r\n"));
        assert_eq!(part_one(&crlf), Some(6));
        assert_eq!(part_one_naive(&crlf), Some(6));
        // An empty item in a list is skipped by both versions.
        let empty_item = example.replace("6-9,8", "6-9,,8");
        assert_eq!(part_one(&empty_item), Some(6));
        assert_eq!(part_one_naive(&empty_item), Some(6));
    }

    #[test]
    fn test_part_one_repeated_wire() {
        // The naive version skips a wire listed twice; the fast parser counts it, so the middle
        // light gets five wires and the input is rejected (our real input lists each wire once).
        let example = advent_of_code::template::read_file("examples", DAY);
        let repeated = format!("{}\n9-6", example.trim());
        assert_eq!(part_one_naive(&repeated), Some(6));
        assert_eq!(part_one(&repeated), None);
    }

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
