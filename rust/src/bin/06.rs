//! Day 6: Obscured Airfield. Algorithm, optimisations and measurements: `docs/day06.md`.

use advent_of_code::fx::FxHashMap;
use std::collections::{HashMap, VecDeque};
use std::ops::{Add, Mul};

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

    /// The four corners of a grid (the only lights with two wires), in node order; `None`
    /// unless there are exactly four.
    fn corners(&self) -> Option<[usize; 4]> {
        let corners: Vec<usize> = (0..self.ids.len())
            .filter(|&n| self.neighbours[n].len() == 2)
            .collect();
        corners.try_into().ok()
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
    let from_corners = lights.corners()?.map(|c| lights.distances(c));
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

/// Largest ID that [`DenseIndex`] stores in a plain `Vec`; a larger one switches to a hash map.
const DENSE_LIMIT: u64 = 1 << 20;

/// Why [`Grid::parse_with`] gave up.
enum ParseError {
    /// Not a list of lights, or not a grid (a light with more than four wires, a wire to itself).
    Invalid,
    /// An ID too large for [`DenseIndex`]: retry with a hash map.
    TooLarge,
}

/// Maps a light ID to its node number 0..n.
trait NodeIndex {
    /// The node of `id`; an unseen `id` gets `fresh` (and the caller adds that node).
    fn node(&mut self, id: u64, fresh: u32) -> Result<u32, ParseError>;
    /// Room for about `lights` lights.
    fn reserve(&mut self, lights: usize);
    /// The node of `id`, if it is a light.
    fn get(&self, id: u64) -> Option<u32>;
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

    fn get(&self, id: u64) -> Option<u32> {
        let slot = *self.0.get(usize::try_from(id).ok()?)?;
        (slot != NONE).then_some(slot)
    }
}

/// Fallback for arbitrary IDs.
impl NodeIndex for FxHashMap<u64, u32> {
    fn node(&mut self, id: u64, fresh: u32) -> Result<u32, ParseError> {
        Ok(*self.entry(id).or_insert(fresh))
    }

    fn reserve(&mut self, lights: usize) {
        HashMap::reserve(self, lights);
    }

    fn get(&self, id: u64) -> Option<u32> {
        HashMap::get(self, &id).copied()
    }
}

/// The index a [`Grid`] keeps from parsing, so [`Grid::nodes_of`] needs no scan.
enum Index {
    Dense(DenseIndex),
    Sparse(FxHashMap<u64, u32>),
}

impl Index {
    fn get(&self, id: u64) -> Option<u32> {
        match self {
            Index::Dense(index) => NodeIndex::get(index, id),
            Index::Sparse(index) => NodeIndex::get(index, id),
        }
    }
}

impl From<DenseIndex> for Index {
    fn from(index: DenseIndex) -> Self {
        Index::Dense(index)
    }
}

impl From<FxHashMap<u64, u32>> for Index {
    fn from(index: FxHashMap<u64, u32>) -> Self {
        Index::Sparse(index)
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
    /// Light ID → node.
    index: Index,
}

impl Grid {
    /// Parses the same format as [`Lights::parse`], byte by byte. `None` also when a light has
    /// more than four wires (not a grid). Unlike [`Lights::parse`] it does not skip a repeated
    /// wire (each wire is listed once in the input) and does not accept spaces around IDs.
    /// Small IDs use [`DenseIndex`], larger ones an `FxHashMap`.
    pub fn parse(input: &str) -> Option<Self> {
        match Self::parse_with(input, DenseIndex::default()) {
            Ok(grid) => Some(grid),
            Err(ParseError::TooLarge) => Self::parse_with(input, FxHashMap::default()).ok(),
            Err(ParseError::Invalid) => None,
        }
    }

    fn parse_with<I: NodeIndex + Into<Index>>(
        input: &str,
        mut index: I,
    ) -> Result<Self, ParseError> {
        let bytes = input.as_bytes();
        // About 12 input bytes per light (ID, dash, wire IDs and commas, newline).
        let estimate = bytes.len() / 12 + 1;
        let mut grid = Self {
            ids: Vec::with_capacity(estimate),
            neighbours: Vec::with_capacity(estimate),
            degree: Vec::with_capacity(estimate),
            index: Index::Dense(DenseIndex::default()), // replaced at the end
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
        grid.index = index.into();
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

/// A position: (column, row) in the unfolded grid, or (x, y) where a light must end up.
pub type Point = (i64, i64);

/// A light that must end up at a given position: (light ID, position).
pub type Anchor = (u64, Point);

/// Lights `1`, `2` and `3` fix the orientation of the grid (from the puzzle text).
pub const ANCHORS: [Anchor; 3] = [(1, (47, 30)), (2, (29, 59)), (3, (56, 35))];

/// The light whose position part two asks for.
pub const TARGET: u64 = 2026;

/// The eight ways to rotate or flip a grid: `[[a, b], [c, d]]` maps (x, y) to
/// (a·x + b·y, c·x + d·y).
const ORIENTATIONS: [[[i64; 2]; 2]; 8] = [
    [[1, 0], [0, 1]],
    [[0, -1], [1, 0]],
    [[-1, 0], [0, -1]],
    [[0, 1], [-1, 0]],
    [[1, 0], [0, -1]],
    [[-1, 0], [0, 1]],
    [[0, 1], [1, 0]],
    [[0, -1], [-1, 0]],
];

/// `m · (x, y)` = (a·x + b·y, c·x + d·y): turns or flips a point by one of the
/// [`ORIENTATIONS`]. Generic, because [`transform`] does the same in `i128`.
fn turn<T: Copy + Add<Output = T> + Mul<Output = T>>(m: &[[T; 2]; 2], (x, y): (T, T)) -> (T, T) {
    (m[0][0] * x + m[0][1] * y, m[1][0] * x + m[1][1] * y)
}

/// `true` when the three points lie on one line. Such anchors need not fix the orientation (a
/// grid flipped along that line fits them too), so both versions reject them.
fn collinear([a, b, c]: [Point; 3]) -> bool {
    (b.0 - a.0) * (c.1 - a.1) == (b.1 - a.1) * (c.0 - a.0)
}

impl Lights {
    /// Grid positions of all lights from two breadth-first searches: from a corner `c` and
    /// from a corner `c2` on the same side (the nearest other corner, `side` wires away). For
    /// a light at column `x`, row `y` (corner `c` at the origin, `c2` at `(side, 0)`) the
    /// distances are `x + y` and `side - x + y`, so `x` and `y` follow from their sum and
    /// difference.
    fn coordinates(&self) -> Option<Vec<Point>> {
        let corners = self.corners()?;
        let from_c = self.distances(corners[0]);
        let c2 = *corners[1..].iter().min_by_key(|&&c| from_c[c])?;
        let side = i64::try_from(from_c[c2]).ok()?;
        let from_c2 = self.distances(c2);
        from_c
            .iter()
            .zip(&from_c2)
            .map(|(&d1, &d2)| {
                let (d1, d2) = (i64::try_from(d1).ok()?, i64::try_from(d2).ok()?);
                Some(((d1 - d2 + side) / 2, (d1 + d2 - side) / 2))
            })
            .collect()
    }
}

/// First, straightforward version of part two (reference for tests and the benchmark).
pub fn part_two_naive(input: &str) -> Option<String> {
    let (x, y) = locate_naive(&Lights::parse(input)?, &ANCHORS, TARGET)?;
    Some(format!("{x},{y}"))
}

/// Unfolds the grid with [`Lights::coordinates`], then tries all eight orientations: the
/// shift is fixed by the first anchor, the other two must fit. Exactly one orientation must
/// fit; it then gives the position of `target`.
pub fn locate_naive(lights: &Lights, anchors: &[Anchor; 3], target: u64) -> Option<Point> {
    let coords = lights.coordinates()?;
    let point = |id: u64| Some(coords[lights.ids.iter().position(|&i| i == id)?]);
    let grid = [
        point(anchors[0].0)?,
        point(anchors[1].0)?,
        point(anchors[2].0)?,
    ];
    if collinear(grid) {
        return None;
    }
    // Turn by `m`, then shift so that the first anchor lands where it should.
    let place = |m: &[[i64; 2]; 2], p: Point| {
        let (turned, first, w) = (turn(m, p), turn(m, grid[0]), anchors[0].1);
        (turned.0 - first.0 + w.0, turned.1 - first.1 + w.1)
    };
    let mut fits = ORIENTATIONS
        .iter()
        .filter(|m| (1..3).all(|k| place(m, grid[k]) == anchors[k].1));
    let m = fits.next()?;
    if fits.next().is_some() {
        return None;
    }
    Some(place(m, point(target)?))
}

/// Positions of all lights in a grid laid out by [`Grid::unfold`].
pub struct Unfolded {
    width: usize,
    /// `pos[node]` = `row * width + column`.
    pos: Vec<u32>,
}

impl Unfolded {
    fn point(&self, node: u32) -> Point {
        let pos = self.pos[node as usize] as usize;
        ((pos % self.width) as i64, (pos / self.width) as i64)
    }
}

impl Grid {
    /// The nodes of the given light IDs (one index lookup each); `None` if one is not a light.
    fn nodes_of<const K: usize>(&self, ids: [u64; K]) -> Option<[u32; K]> {
        let mut nodes = [NONE; K];
        for (node, id) in nodes.iter_mut().zip(ids) {
            *node = self.index.get(id)?;
        }
        Some(nodes)
    }

    /// Lays the grid out row by row, starting at a corner. `None` if the lights do not form a
    /// complete rectangular grid (at least 2 × 2).
    ///
    /// 1. Rows 0 and 1 are built together, column by column, like a zipper: the corner's two
    ///    neighbours start row 0 and row 1; the light below `top[x]` is the only unplaced
    ///    common neighbour of `top[x]` and `bottom[x - 1]`; the next light of row 0 is the only
    ///    unplaced neighbour of `top[x]`. Row 0 ends at a light with no unplaced neighbour.
    /// 2. Every further row: the light below is the only unplaced neighbour of the light above.
    /// 3. Check: every light is placed, has the wires to its left and upper neighbours and
    ///    exactly as many wires as its position in the grid allows. Then the wires are exactly
    ///    those of the grid, so the layout is right whatever was picked in steps 1 and 2.
    pub fn unfold(&self) -> Option<Unfolded> {
        let count = self.ids.len();
        let corner = (0..count).find(|&n| self.degree[n] == 2)? as u32;
        // During the build `pos` only marks placed lights (0); real positions come at the end.
        let mut pos = vec![NONE; count];
        let place = |node: u32, pos: &mut Vec<u32>| pos[node as usize] = 0;
        let unplaced = |node: &&u32, pos: &Vec<u32>| pos[**node as usize] == NONE;

        let (right, down) = (self.wires(corner)[0], self.wires(corner)[1]);
        // `top` becomes the whole layout (each light is placed once, so at most `count`);
        // `bottom` holds one row, guessed as for a square grid.
        let mut top = Vec::with_capacity(count);
        top.push(corner);
        let mut bottom = Vec::with_capacity(count.isqrt() + 1);
        bottom.push(down);
        place(corner, &mut pos);
        place(down, &mut pos);
        place(right, &mut pos);
        let mut here = right;
        loop {
            let left_below = self.wires(*bottom.last()?);
            let below = *self
                .wires(here)
                .iter()
                .find(|n| unplaced(n, &pos) && left_below.contains(n))?;
            place(below, &mut pos);
            top.push(here);
            bottom.push(below);
            match self.wires(here).iter().find(|n| unplaced(n, &pos)) {
                Some(&next) => {
                    place(next, &mut pos);
                    here = next;
                }
                None => break,
            }
        }

        let width = top.len();
        let mut order = top;
        order.append(&mut bottom);
        'rows: loop {
            let above = order.len() - width;
            for column in 0..width {
                match self
                    .wires(order[above + column])
                    .iter()
                    .find(|n| unplaced(n, &pos))
                {
                    Some(&next) => {
                        place(next, &mut pos);
                        order.push(next);
                    }
                    None if column == 0 => break 'rows,
                    None => return None,
                }
            }
        }

        if order.len() != count {
            return None;
        }
        let height = count / width;
        for (i, &node) in order.iter().enumerate() {
            let (x, y) = (i % width, i / width);
            let wires = self.wires(node);
            let expected = 4
                - usize::from(x == 0)
                - usize::from(x == width - 1)
                - usize::from(y == 0)
                - usize::from(y == height - 1);
            if wires.len() != expected
                || (x > 0 && !wires.contains(&order[i - 1]))
                || (y > 0 && !wires.contains(&order[i - width]))
            {
                return None;
            }
            pos[node as usize] = i as u32;
        }
        Some(Unfolded { width, pos })
    }
}

/// Maps grid positions onto required positions: the rotation/flip `M` with `M·d = t` for the
/// differences `d` (grid) and `t` (required) from the first anchor to the other two, solved as
/// `M = T · D⁻¹ = T · adj(D) / det(D)`. `None` if the anchors are collinear in the grid or if
/// `M` is not one of the eight rotations/flips (a different scale, a skewed grid, or
/// positions that cannot be reached by any orientation).
fn transform(grid: [Point; 3], anchors: &[Anchor; 3], target: Point) -> Option<Point> {
    let to_i128 = |(x, y): Point| (i128::from(x), i128::from(y));
    let (g0, g1, g2) = (to_i128(grid[0]), to_i128(grid[1]), to_i128(grid[2]));
    let (w0, w1, w2) = (
        to_i128(anchors[0].1),
        to_i128(anchors[1].1),
        to_i128(anchors[2].1),
    );
    let (d1, d2) = ((g1.0 - g0.0, g1.1 - g0.1), (g2.0 - g0.0, g2.1 - g0.1));
    let (t1, t2) = ((w1.0 - w0.0, w1.1 - w0.1), (w2.0 - w0.0, w2.1 - w0.1));
    let det = d1.0 * d2.1 - d1.1 * d2.0;
    if det == 0 {
        return None;
    }
    // T · adj(D), where adj([[d1.0, d2.0], [d1.1, d2.1]]) = [[d2.1, -d2.0], [-d1.1, d1.0]].
    let scaled = [
        [t1.0 * d2.1 - t2.0 * d1.1, t2.0 * d1.0 - t1.0 * d2.0],
        [t1.1 * d2.1 - t2.1 * d1.1, t2.1 * d1.0 - t1.1 * d2.0],
    ];
    let mut m = [[0i128; 2]; 2];
    for (row, scaled_row) in m.iter_mut().zip(&scaled) {
        for (entry, &value) in row.iter_mut().zip(scaled_row) {
            if value % det != 0 {
                return None;
            }
            *entry = value / det;
        }
    }
    // A rotation or flip of the grid: entries 0 or ±1, columns of length 1 and perpendicular.
    let unit = |a: i128, b: i128| a * a + b * b == 1;
    if !unit(m[0][0], m[1][0])
        || !unit(m[0][1], m[1][1])
        || m[0][0] * m[0][1] + m[1][0] * m[1][1] != 0
    {
        return None;
    }
    let (x, y) = turn(
        &m,
        (i128::from(target.0) - g0.0, i128::from(target.1) - g0.1),
    );
    Some((i64::try_from(w0.0 + x).ok()?, i64::try_from(w0.1 + y).ok()?))
}

/// Unfolds the grid row by row ([`Grid::unfold`]) and solves the orientation from the anchors
/// directly ([`transform`]) instead of trying all eight.
pub fn locate(grid: &Grid, anchors: &[Anchor; 3], target: u64) -> Option<Point> {
    let nodes = grid.nodes_of([anchors[0].0, anchors[1].0, anchors[2].0, target])?;
    let unfolded = grid.unfold()?;
    let [a, b, c, t] = nodes.map(|node| unfolded.point(node));
    transform([a, b, c], anchors, t)
}

/// Byte-level parser into a flat grid (as in part one), unfold, solve the orientation.
pub fn part_two(input: &str) -> Option<String> {
    let (x, y) = locate(&Grid::parse(input)?, &ANCHORS, TARGET)?;
    Some(format!("{x},{y}"))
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

    use advent_of_code::rng::XorShift as Rng;

    /// A `width` × `height` grid with distinct random IDs (gaps between them, all
    /// `>= min_id`), every wire listed once from a random end, lines in random order. Returns
    /// the input and the ID of the light in the middle (row `height / 2`, column `width / 2`).
    fn generate(width: usize, height: usize, min_id: u64, seed: u64) -> (String, u64) {
        let (input, ids) = generate_layout(width, height, min_id, &mut Rng(seed));
        (input, ids[(height / 2) * width + width / 2])
    }

    /// Like [`generate`], but returns the IDs row by row (`ids[row * width + column]`).
    fn generate_layout(
        width: usize,
        height: usize,
        min_id: u64,
        rng: &mut Rng,
    ) -> (String, Vec<u64>) {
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
        (lines.join("\n"), ids)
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

    /// The part-two example: the example grid with lights 1, 2, 3 at these positions.
    const EXAMPLE_ANCHORS: [Anchor; 3] = [(1, (11, 20)), (2, (10, 22)), (3, (12, 20))];

    /// Both versions of part two on one input.
    fn locate_both(input: &str, anchors: &[Anchor; 3], target: u64) -> [Option<Point>; 2] {
        [
            Lights::parse(input).and_then(|l| locate_naive(&l, anchors, target)),
            Grid::parse(input).and_then(|g| locate(&g, anchors, target)),
        ]
    }

    #[test]
    fn test_part_two_example() {
        let example = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(
            locate_both(&example, &EXAMPLE_ANCHORS, 7),
            [Some((12, 22)); 2]
        );
        // Every light of the example (worked out by hand from the picture in the puzzle).
        for (id, expected) in [
            (4, (10, 20)),
            (9, (10, 21)),
            (2, (10, 22)),
            (1, (11, 20)),
            (6, (11, 21)),
            (5, (11, 22)),
            (3, (12, 20)),
            (8, (12, 21)),
            (7, (12, 22)),
        ] {
            let both = locate_both(&example, &EXAMPLE_ANCHORS, id);
            assert_eq!(both, [Some(expected); 2], "light {id}");
        }
    }

    #[test]
    fn test_part_two() {
        // The real anchors do not fit the 3 × 3 example (lights 1 and 3 would be too far
        // apart), so there is no answer.
        let example = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_two(&example), None);
        assert_eq!(part_two_naive(&example), None);
    }

    #[test]
    fn test_part_two_edge_cases() {
        let example = advent_of_code::template::read_file("examples", DAY);
        let with_anchor = |id: u64, at: Point| [(1, (11, 20)), (2, (10, 22)), (id, at)];
        for (anchors, target, expected, why) in [
            (EXAMPLE_ANCHORS, 1, Some((11, 20)), "target is an anchor"),
            (EXAMPLE_ANCHORS, 10, None, "target is not a light"),
            (with_anchor(10, (12, 20)), 7, None, "anchor is not a light"),
            // 4, 1, 3 form the left column: collinear, the orientation is not fixed.
            (
                [(4, (0, 0)), (1, (0, 1)), (3, (0, 2))],
                7,
                None,
                "collinear anchors",
            ),
            (
                [(1, (0, 0)), (1, (0, 0)), (3, (1, 0))],
                7,
                None,
                "repeated anchor",
            ),
            (with_anchor(3, (13, 20)), 7, None, "twice the distance"),
            (with_anchor(3, (12, 21)), 7, None, "skewed grid"),
        ] {
            assert_eq!(
                locate_both(&example, &anchors, target),
                [expected; 2],
                "{why}"
            );
        }
    }

    #[test]
    fn test_part_two_rejects_broken_grids() {
        let example = advent_of_code::template::read_file("examples", DAY);
        let fast = |input: &str| Grid::parse(input).and_then(|g| locate(&g, &EXAMPLE_ANCHORS, 7));
        for input in [
            "",
            "1-2,x",
            "1-2,3,4,5,6",
            &format!("{}\n4-6", example.trim()), // extra diagonal wire
            // Wires the parser accepts (nobody gets a fifth wire); only the layout check in
            // `unfold` catches them.
            &format!("{}\n4-2", example.trim()), // two corners joined
            &format!("{}\n1-5", example.trim()), // across the middle row
            &example.replace("7-8", "7-"),       // missing wire
            &format!("{}\n10-11", example.trim()), // a second, separate piece
            "1-2\n2-3\n3-1",                     // a triangle
            "1-2\n2-3",                          // a path (no corner with two wires at an end)
        ] {
            assert_eq!(fast(input), None, "{input:?}");
        }
    }

    #[test]
    fn test_part_two_matches_naive_on_generated_grids() {
        let mut rng = Rng(42);
        let sizes = [
            (2, 2),
            (3, 3),
            (2, 5),
            (5, 2),
            (4, 7),
            (10, 3),
            (9, 9),
            (41, 41),
        ];
        for (width, height) in sizes {
            for min_id in [1, DENSE_LIMIT, 1 << 40] {
                for (k, m) in ORIENTATIONS.iter().enumerate() {
                    let (input, ids) = generate_layout(width, height, min_id, &mut rng);
                    let at = |i: usize| ((i % width) as i64, (i / width) as i64);
                    // Random anchors that are not on one line, a random target and shift.
                    let mut picks = [0; 3];
                    while {
                        picks = picks.map(|_| rng.below(ids.len()));
                        collinear(picks.map(at))
                    } {}
                    let target = rng.below(ids.len());
                    let shift = (rng.below(2001) as i64 - 1000, rng.below(2001) as i64 - 1000);
                    let world = |i: usize| {
                        let (x, y) = turn(m, at(i));
                        (x + shift.0, y + shift.1)
                    };
                    let anchors = picks.map(|i| (ids[i], world(i)));
                    let both = locate_both(&input, &anchors, ids[target]);
                    let what = format!("{width}x{height}, min ID {min_id}, orientation {k}");
                    assert_eq!(both, [Some(world(target)); 2], "{what}");
                }
            }
        }
    }
}
