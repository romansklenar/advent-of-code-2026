//! Day 12: Unfathomable Workshop. Algorithm and measurements: `docs/day12.md`.
//!
//! The shared reference algorithm (`../docs/algorithms.md`, the Go/Rattle model): a block of
//! level 0 is a single cell of a mundane tile, and a block of level L is an n × n grid of level
//! L − 1 blocks (level 1: a tile). Each block has a door in the middle of each side. A cell's
//! four doors are 0 apart (floor) or unreachable (wall). If no border door off a side's middle
//! connects to another border door, a block of any level is described by a 4 × 4 matrix of
//! distances between its four middle doors, computed from the matrices one level down by
//! Dijkstra. Every block that is built is checked for that property; otherwise the input is
//! refused (unsupported, `None`).
advent_of_code::solution!(12, 1);

use std::cmp::Reverse;
use std::collections::{BinaryHeap, HashMap};

/// Recursive expansions asked for by the puzzle.
pub const EXPANSIONS: usize = 8;

/// The room the workshop starts with, deployed in recursive mode.
const START: char = 'T';

/// An unreachable door.
const INF: u64 = u64::MAX;

/// Sides, in the order used by the 4 × 4 door matrices; the side facing `side` is `3 - side`.
const UP: usize = 0;
const LEFT: usize = 1;
const RIGHT: usize = 2;
const DOWN: usize = 3;

/// Distances between the middle doors of a block's four sides, `INF` if unreachable.
type Matrix = [[u64; 4]; 4];

/// The blocks of level 0, indexed by the values of a tile: a wall cell and a floor cell.
const WALL: usize = 0;
const FLOOR: usize = 1;
const CELLS: [Matrix; 2] = [[[INF; 4]; 4], [[0; 4]; 4]];

/// Why there is no answer. `part_one` turns every case into `None`; the tests tell them apart.
#[derive(Debug, PartialEq)]
enum Error {
    /// Well-formed, but no rooms or no path from the left column to the right one.
    NoAnswer,
    /// An unknown or repeated room name, no room `T`, or diagrams that are not n × n, n odd.
    Malformed,
    /// A block passable through a border door off the middle of a side, or a distance beyond
    /// `u64`.
    Unsupported,
}

struct Room {
    /// The recursive diagram: the index of each room, n rows of n.
    grid: Vec<Vec<usize>>,
    /// The mundane diagram: `WALL` or `FLOOR`, n rows of n.
    tile: Vec<Vec<usize>>,
}

struct Schematic {
    n: usize,
    rooms: Vec<Room>,
    /// The index of room `START`.
    start: usize,
}

/// The room name of a header line such as `Room "T":`.
fn header(line: &str) -> Option<char> {
    let mut chars = line.strip_prefix("Room \"")?.strip_suffix("\":")?.chars();
    match (chars.next(), chars.next()) {
        (Some(name), None) => Some(name),
        _ => None,
    }
}

/// Reads `Room "X":` headers, each followed by its recursive and its mundane diagram (n rows
/// each). Blank lines and the whitespace around a line are ignored.
fn parse(input: &str) -> Result<Schematic, Error> {
    let mut names: Vec<char> = Vec::new();
    let mut bodies: Vec<Vec<&str>> = Vec::new();
    for line in input.lines().map(str::trim).filter(|line| !line.is_empty()) {
        if let Some(name) = header(line) {
            names.push(name);
            bodies.push(Vec::new());
        } else {
            bodies.last_mut().ok_or(Error::Malformed)?.push(line);
        }
    }
    if names.is_empty() {
        return Err(Error::NoAnswer);
    }
    let mut index = HashMap::new();
    for (i, &name) in names.iter().enumerate() {
        if index.insert(name, i).is_some() {
            return Err(Error::Malformed);
        }
    }
    let start = *index.get(&START).ok_or(Error::Malformed)?;
    let n = bodies[0].len() / 2;
    let mut rooms = Vec::new();
    for body in &bodies {
        if n.is_multiple_of(2) || body.len() != 2 * n {
            return Err(Error::Malformed);
        }
        let mut grid = Vec::new();
        let mut tile = Vec::new();
        for (row, line) in body.iter().enumerate() {
            let mut cells = Vec::new();
            for c in line.chars() {
                let cell = match c {
                    _ if row < n => index.get(&c).copied(),
                    '#' => Some(WALL),
                    '.' => Some(FLOOR),
                    _ => None,
                };
                cells.push(cell.ok_or(Error::Malformed)?);
            }
            if cells.len() != n {
                return Err(Error::Malformed);
            }
            if row < n {
                grid.push(cells);
            } else {
                tile.push(cells);
            }
        }
        rooms.push(Room { grid, tile });
    }
    Ok(Schematic { n, rooms, start })
}

/// The `i`-th door along `side` on the border of an n × n block: node `cell * 4 + side`, where
/// `cell = r * n + c` is the child block at row `r`, column `c`.
fn door(n: usize, side: usize, i: usize) -> usize {
    let cell = match side {
        UP => i,
        LEFT => i * n,
        RIGHT => i * n + n - 1,
        _ => (n - 1) * n + i,
    };
    cell * 4 + side
}

/// The door across the boundary from `side` of child `cell`, if that side is not on the border.
fn facing(n: usize, cell: usize, side: usize) -> Option<usize> {
    let (r, c) = (cell / n, cell % n);
    let neighbour = match side {
        UP if r > 0 => cell - n,
        LEFT if c > 0 => cell - 1,
        RIGHT if c + 1 < n => cell + 1,
        DOWN if r + 1 < n => cell + n,
        _ => return None,
    };
    Some(neighbour * 4 + 3 - side)
}

fn find(parent: &mut [usize], x: usize) -> usize {
    let mut root = x;
    while parent[root] != root {
        root = parent[root];
    }
    let mut y = x;
    while parent[y] != root {
        let next = parent[y];
        parent[y] = root;
        y = next;
    }
    root
}

fn union(parent: &mut [usize], a: usize, b: usize) {
    let (ra, rb) = (find(parent, a), find(parent, b));
    parent[ra] = rb;
}

/// Whether a border door off a side's middle connects to another border door of the block
/// (then four middle doors cannot describe it). Union-find over the children's doors.
fn has_side_door<'a>(n: usize, inside: impl Fn(usize) -> &'a Matrix) -> bool {
    let nodes = n * n * 4;
    let mut parent: Vec<usize> = (0..nodes).collect();
    for cell in 0..n * n {
        let m = inside(cell);
        for (a, row) in m.iter().enumerate() {
            for (b, &steps) in row.iter().enumerate().skip(a + 1) {
                if steps != INF {
                    union(&mut parent, cell * 4 + a, cell * 4 + b);
                }
            }
        }
        for side in [RIGHT, DOWN] {
            if let Some(other) = facing(n, cell, side) {
                union(&mut parent, cell * 4 + side, other);
            }
        }
    }
    // Per union-find root: how many border doors, and whether one is off a side's middle.
    let mut border_doors = vec![0u32; nodes];
    let mut off_middle = vec![false; nodes];
    for side in 0..4 {
        for i in 0..n {
            let root = find(&mut parent, door(n, side, i));
            border_doors[root] += 1;
            off_middle[root] |= i != n / 2;
        }
    }
    (0..nodes).any(|root| border_doors[root] > 1 && off_middle[root])
}

/// The door matrix of a block made of an n × n grid of child blocks, `plan[r][c]` indexing
/// their matrices in `below`. Node `cell * 4 + side` is the door on `side` of child `cell`;
/// inside a child its matrix gives the weights, and facing doors of neighbours are 1 apart.
fn block_matrix(plan: &[Vec<usize>], below: &[Matrix], n: usize) -> Result<Matrix, Error> {
    let children: Vec<&Matrix> = plan.iter().flatten().map(|&room| &below[room]).collect();
    let inside = |cell: usize| children[cell];
    if has_side_door(n, inside) {
        return Err(Error::Unsupported);
    }
    // Dijkstra from three middle doors; distances are symmetric, the diagonal is never read.
    let rows = [UP, LEFT, RIGHT]
        .iter()
        .map(|&from| distances(n, inside, door(n, from, n / 2)))
        .collect::<Result<Vec<_>, _>>()?;
    Ok(std::array::from_fn(|a| {
        std::array::from_fn(|b| match (a.min(b), a.max(b)) {
            (lo, hi) if lo != hi => rows[lo][door(n, hi, n / 2)],
            _ => INF,
        })
    }))
}

/// Dijkstra over the doors of a block's children from `source` (see [`block_matrix`]).
fn distances<'a>(
    n: usize,
    inside: impl Fn(usize) -> &'a Matrix,
    source: usize,
) -> Result<Vec<u64>, Error> {
    let mut dist = vec![INF; n * n * 4];
    let mut heap = BinaryHeap::new();
    dist[source] = 0;
    heap.push(Reverse((0u64, source)));
    while let Some(Reverse((d, node))) = heap.pop() {
        if d > dist[node] {
            continue; // stale entry
        }
        let (cell, side) = (node / 4, node % 4);
        let m = inside(cell);
        // The child's other three doors, and the facing door of the neighbour.
        let within = (0..4)
            .filter(|&to| to != side && m[side][to] != INF)
            .map(|to| (cell * 4 + to, m[side][to]));
        let across = facing(n, cell, side).map(|other| (other, 1));
        for (next, weight) in within.chain(across) {
            let nd = d.checked_add(weight).ok_or(Error::Unsupported)?;
            if nd < dist[next] {
                dist[next] = nd;
                heap.push(Reverse((nd, next)));
            }
        }
    }
    Ok(dist)
}

/// The fewest steps across the workshop after `expansions` recursive expansions: door
/// matrices bottom up, only for the rooms that occur as a block of each level.
fn fewest_steps(input: &str, expansions: usize) -> Result<u64, Error> {
    let s = parse(input)?;
    // The final map is a block of level `expansions + 2` (level 1 is a tile).
    let top = expansions + 2;
    let mut needed = vec![vec![false; s.rooms.len()]; top + 1];
    needed[top][s.start] = true;
    for level in (2..=top).rev() {
        for (i, room) in s.rooms.iter().enumerate() {
            if needed[level][i] {
                for &child in room.grid.iter().flatten() {
                    needed[level - 1][child] = true;
                }
            }
        }
    }
    let mut matrices: Vec<Matrix> = Vec::new();
    for (level, needed_here) in needed.iter().enumerate().skip(1) {
        let mut next = vec![[[INF; 4]; 4]; s.rooms.len()];
        for (i, room) in s.rooms.iter().enumerate() {
            if needed_here[i] {
                next[i] = if level == 1 {
                    block_matrix(&room.tile, &CELLS, s.n)?
                } else {
                    block_matrix(&room.grid, &matrices, s.n)?
                };
            }
        }
        matrices = next;
    }
    match matrices[s.start][LEFT][RIGHT] {
        INF => Err(Error::NoAnswer),
        steps => Ok(steps),
    }
}

/// The reference for any number of expansions (`part_one` uses [`EXPANSIONS`]).
pub fn solve(input: &str, expansions: usize) -> Option<u64> {
    fewest_steps(input, expansions).ok()
}

pub fn part_one(input: &str) -> Option<u64> {
    solve(input, EXPANSIONS)
}

// --- Naive twin (test oracle) ----------------------------------------------------------------

/// Builds the block of `room` at `level` as a full map (`true` = floor): level 1 is the mundane
/// tile, level L the recursive diagram filled with level L − 1 blocks. The side is n^level.
fn build(s: &Schematic, room: usize, level: usize) -> Vec<Vec<bool>> {
    if level == 1 {
        let tile = &s.rooms[room].tile;
        return tile
            .iter()
            .map(|row| row.iter().map(|&c| c == FLOOR).collect())
            .collect();
    }
    let parts: Vec<Vec<Vec<Vec<bool>>>> = s.rooms[room]
        .grid
        .iter()
        .map(|row| row.iter().map(|&r| build(s, r, level - 1)).collect())
        .collect();
    let side = parts[0][0].len();
    let mut map = vec![vec![false; side * s.n]; side * s.n];
    for (i, row) in parts.iter().enumerate() {
        for (j, part) in row.iter().enumerate() {
            for (r, line) in part.iter().enumerate() {
                map[i * side + r][j * side..(j + 1) * side].copy_from_slice(line);
            }
        }
    }
    map
}

/// The first straightforward version, kept as the test oracle: build the whole map after
/// `expansions` expansions and walk it by BFS from every floor cell of the left column to any of
/// the right column. Only for small sizes: the full puzzle map has a side of n^10. It solves
/// every layout, including the ones the reference refuses.
pub fn solve_naive(input: &str, expansions: usize) -> Option<u64> {
    let s = parse(input).ok()?;
    let map = build(&s, s.start, expansions + 2);
    let size = map.len();
    let mut seen = vec![vec![false; size]; size];
    let mut frontier: Vec<(usize, usize)> =
        (0..size).filter(|&r| map[r][0]).map(|r| (r, 0)).collect();
    for &(r, c) in &frontier {
        seen[r][c] = true;
    }
    let mut steps = 0;
    while !frontier.is_empty() {
        if frontier.iter().any(|&(_, c)| c == size - 1) {
            return Some(steps);
        }
        let mut next = Vec::new();
        for (r, c) in frontier {
            let neighbours = [
                (r.wrapping_sub(1), c),
                (r + 1, c),
                (r, c.wrapping_sub(1)),
                (r, c + 1),
            ];
            for (nr, nc) in neighbours {
                if nr < size && nc < size && map[nr][nc] && !seen[nr][nc] {
                    seen[nr][nc] = true;
                    next.push((nr, nc));
                }
            }
        }
        frontier = next;
        steps += 1;
    }
    None
}

/// The fastest Rust version ("best per language" benchmark), restored from commit `90e72ff`;
/// see `docs/day12.md`.
pub mod best {
    use std::cmp::Reverse;
    use std::collections::{BinaryHeap, VecDeque};

    /// Recursive expansions asked for by the puzzle (the final map is the start room's template
    /// expanded this many times and then deployed in mundane mode).
    pub const EXPANSIONS: usize = 8;

    /// The schematic: every room's template (names, as room indices) and its mundane map
    /// (`true` = empty), and the index of the start room `T`. `parse` checks that all templates
    /// are `n × n` and all mundane maps `m × m`.
    pub struct Schematic {
        pub start: usize,
        pub templates: Vec<Vec<Vec<usize>>>,
        pub mundane: Vec<Vec<Vec<bool>>>,
    }

    /// Room names must be single characters (templates spell rooms by one character each).
    /// `\r\n` line endings are accepted.
    pub fn parse(input: &str) -> Schematic {
        let input = input.replace("\r\n", "\n");
        let mut names = Vec::new();
        let mut raw: Vec<(Vec<&str>, Vec<&str>)> = Vec::new();
        for block in input.split("Room \"").skip(1) {
            let (name, body) = block.split_once("\":").expect("room header");
            assert!(name.len() == 1, "room name {name:?} is not one character");
            let mut parts = body
                .split("\n\n")
                .map(str::trim)
                .filter(|p| !p.is_empty())
                .map(|p| p.lines().map(str::trim).collect::<Vec<_>>());
            let template = parts.next().expect("template");
            let mundane = parts.next().expect("mundane map");
            names.push(name.as_bytes()[0]);
            raw.push((template, mundane));
        }
        let square =
            |rows: &[&str], size: usize| rows.len() == size && rows.iter().all(|r| r.len() == size);
        let (n, m) = (raw[0].0.len(), raw[0].1.len());
        assert!(
            raw.iter().all(|(t, mu)| square(t, n) && square(mu, m)),
            "templates must all be {n} × {n} and mundane maps {m} × {m}"
        );
        let index = |c: u8| names.iter().position(|&n| n == c).expect("unknown room");
        let templates = raw
            .iter()
            .map(|(t, _)| {
                t.iter()
                    .map(|row| row.bytes().map(index).collect())
                    .collect()
            })
            .collect();
        let mundane = raw
            .iter()
            .map(|(_, m)| {
                m.iter()
                    .map(|row| row.bytes().map(|b| b == b'.').collect())
                    .collect()
            })
            .collect();
        Schematic {
            start: index(b'T'),
            templates,
            mundane,
        }
    }

    /// The four neighbours of a cell (up, down, left, right); off-grid ones have a coordinate
    /// of `usize::MAX` or `size`, so callers check `< size`.
    fn neighbours(r: usize, c: usize) -> [(usize, usize); 4] {
        [
            (r.wrapping_sub(1), c),
            (r + 1, c),
            (r, c.wrapping_sub(1)),
            (r, c + 1),
        ]
    }

    // --- Hierarchical solution -------------------------------------------------------------

    // Sides, numbered so that the opposite side is `side ^ 2`.
    const N: u8 = 0;
    const E: u8 = 1;
    const S: u8 = 2;
    const W: u8 = 3;

    /// A block (a room's template expanded some number of times, or a mundane room) as seen
    /// from outside: the cells on its border that a path can use to pass through it
    /// (`ports`: side and position along that side) and the shortest distances between them
    /// inside the block (`u64::MAX` = not connected).
    pub struct Summary {
        pub ports: Vec<(u8, u64)>,
        pub dist: Vec<Vec<u64>>,
    }

    /// A mundane room: its border openings and BFS distances between them.
    fn mundane_summary(map: &[Vec<bool>]) -> Summary {
        let m = map.len();
        let mut openings = Vec::new();
        for k in 0..m {
            for (side, (r, c)) in [(N, (0, k)), (E, (k, m - 1)), (S, (m - 1, k)), (W, (k, 0))] {
                // An open corner cell is a real passage between its two sides (enter from the
                // north, leave to the west), so it is a port of both, at distance 0. The pair
                // also keeps `prune` from dropping it when nothing else is reachable.
                if map[r][c] {
                    openings.push((side, k as u64, (r, c)));
                }
            }
        }
        let dist: Vec<Vec<u64>> = openings
            .iter()
            .map(|&(_, _, start)| {
                let mut d = vec![vec![u64::MAX; m]; m];
                let mut queue = VecDeque::from([start]);
                d[start.0][start.1] = 0;
                while let Some((r, c)) = queue.pop_front() {
                    for (nr, nc) in neighbours(r, c) {
                        if nr < m && nc < m && map[nr][nc] && d[nr][nc] == u64::MAX {
                            d[nr][nc] = d[r][c] + 1;
                            queue.push_back((nr, nc));
                        }
                    }
                }
                openings.iter().map(|&(_, _, (r, c))| d[r][c]).collect()
            })
            .collect();
        prune(
            openings.iter().map(|&(side, pos, _)| (side, pos)).collect(),
            dist,
        )
    }

    /// Builds a summary, dropping ports that lead to no other port: no path can pass through
    /// them.
    fn prune(ports: Vec<(u8, u64)>, dist: Vec<Vec<u64>>) -> Summary {
        let keep: Vec<usize> = (0..ports.len())
            .filter(|&a| (0..ports.len()).any(|b| a != b && dist[a][b] != u64::MAX))
            .collect();
        Summary {
            ports: keep.iter().map(|&a| ports[a]).collect(),
            dist: keep
                .iter()
                .map(|&a| keep.iter().map(|&b| dist[a][b]).collect())
                .collect(),
        }
    }

    /// The summary of a template of `n × n` child blocks (each `side` cells wide): a graph whose
    /// nodes are all child ports, with the children's internal distances and 1-step links
    /// between facing ports of neighbouring children; Dijkstra from the ports on the outer
    /// border.
    fn compose(template: &[Vec<usize>], child: &[Summary], side: u64) -> Summary {
        let n = template.len();
        // first[i * n + j]: the first node id of child cell (i, j); first[n * n]: node count.
        let mut first = Vec::with_capacity(n * n + 1);
        first.push(0);
        for &room in template.iter().flatten() {
            first.push(first.last().unwrap() + child[room].ports.len());
        }
        let total = first[n * n];
        // Adjacency in compressed form: the edges of node `u` are `edges[start[u]..start[u + 1]]`.
        // Nodes are numbered in the order they are visited below, so `start` fills as we go.
        let mut start = Vec::with_capacity(total + 1);
        let mut edges: Vec<(usize, u64)> = Vec::with_capacity(total * 4);
        let mut border = Vec::new(); // node ids of the ports on the outer border
        let mut ports = Vec::new(); // their (side, position on the block's side)
        for i in 0..n {
            for j in 0..n {
                let here = &child[template[i][j]];
                let base = first[i * n + j];
                for (a, &(sa, pa)) in here.ports.iter().enumerate() {
                    debug_assert_eq!(start.len(), base + a);
                    start.push(edges.len());
                    for (b, &d) in here.dist[a].iter().enumerate() {
                        if d != u64::MAX && a != b {
                            edges.push((base + b, d));
                        }
                    }
                    // The facing neighbour; its matching port is on the opposite side.
                    let neighbour = match sa {
                        N if i > 0 => Some((i - 1, j)),
                        S if i + 1 < n => Some((i + 1, j)),
                        W if j > 0 => Some((i, j - 1)),
                        E if j + 1 < n => Some((i, j + 1)),
                        _ => None,
                    };
                    match neighbour {
                        Some((ni, nj)) => {
                            let there = &child[template[ni][nj]];
                            if let Some(b) = there.ports.iter().position(|&p| p == (sa ^ 2, pa)) {
                                edges.push((first[ni * n + nj] + b, 1));
                            }
                        }
                        None => {
                            let offset = if sa == N || sa == S { j } else { i } as u64 * side;
                            border.push(base + a);
                            ports.push((sa, offset + pa));
                        }
                    }
                }
            }
        }
        start.push(edges.len());
        // Distances are symmetric (every link exists in both directions), so the last border
        // port needs no Dijkstra of its own: its row is the column filled by the others.
        let mut dist = vec![vec![u64::MAX; border.len()]; border.len()];
        let mut best = vec![u64::MAX; total];
        let mut heap = BinaryHeap::new();
        for a in 0..border.len().saturating_sub(1) {
            best.fill(u64::MAX);
            best[border[a]] = 0;
            heap.push(Reverse((0, border[a])));
            while let Some(Reverse((d, u))) = heap.pop() {
                if d > best[u] {
                    continue;
                }
                for &(v, w) in &edges[start[u]..start[u + 1]] {
                    if d + w < best[v] {
                        best[v] = d + w;
                        heap.push(Reverse((d + w, v)));
                    }
                }
            }
            for (b, &dst) in border.iter().enumerate() {
                dist[a][b] = best[dst];
                dist[b][a] = best[dst];
            }
        }
        if let Some(last) = border.len().checked_sub(1) {
            dist[last][last] = 0;
        }
        prune(ports, dist)
    }

    /// Shortest crossing from the left to the right side of the start room expanded
    /// `expansions` times, from summaries built level by level for every room type.
    pub fn solve(input: &str, expansions: usize) -> Option<u64> {
        let s = parse(input);
        let mut level: Vec<Summary> = s.mundane.iter().map(|m| mundane_summary(m)).collect();
        let mut side = s.mundane[0].len() as u64;
        // The start template is level 1; each recursive expansion adds a level.
        for _ in 0..expansions + 1 {
            level = s
                .templates
                .iter()
                .map(|t| compose(t, &level, side))
                .collect();
            side *= s.templates[0].len() as u64;
        }
        let top = &level[s.start];
        let mut best = u64::MAX;
        for (a, &(sa, _)) in top.ports.iter().enumerate() {
            for (b, &(sb, _)) in top.ports.iter().enumerate() {
                if sa == W && sb == E {
                    best = best.min(top.dist[a][b]);
                }
            }
        }
        (best != u64::MAX).then_some(best)
    }

    pub fn part_one_best(input: &str) -> Option<u64> {
        solve(input, EXPANSIONS)
    }

    #[cfg(test)]
    mod tests {
        use super::*;
        use advent_of_code::rng::XorShift;
        use advent_of_code::template::read_file;

        /// A random schematic: 2–5 rooms (one of them `T`) with 5 × 5 templates and 5 × 5
        /// mundane maps with random walls inside (one size for both, so today's naive walk
        /// accepts it too). With `general` the border is random too, so
        /// openings can be anywhere; otherwise it is wall except a door (open or not) in the
        /// middle of each side, as in the puzzle.
        fn random_schematic(rng: &mut XorShift, general: bool) -> String {
            let names: Vec<char> = "Tabcd".chars().take(2 + rng.below(4)).collect();
            let mut text = String::new();
            for &name in &names {
                text += &format!("Room \"{name}\":\n\n");
                for _ in 0..5 {
                    let row: String = (0..5).map(|_| names[rng.below(names.len())]).collect();
                    text += &row;
                    text.push('\n');
                }
                text.push('\n');
                let open = 30 + rng.below(50);
                for r in 0..5 {
                    let row: String = (0..5)
                        .map(|c| {
                            let border = r == 0 || r == 4 || c == 0 || c == 4;
                            let door = (r == 2) != (c == 2);
                            if border && !general && !door {
                                '#'
                            } else if rng.below(100) < open {
                                '.'
                            } else {
                                '#'
                            }
                        })
                        .collect();
                    text += &row;
                    text.push('\n');
                }
                text.push('\n');
            }
            text
        }

        /// The best variant must match today's naive walk, also on layouts the reference
        /// refuses (openings anywhere on the border).
        #[test]
        fn test_best_matches_naive_on_random_schematics() {
            use super::super::solve_naive;
            let mut rng = XorShift(0x1212_2026_0000_0001);
            let mut found = 0;
            for k in 0..300 {
                // Every third schematic has openings anywhere on the border: the number of
                // ports then grows with every level, so those stop at no expansion (one
                // template level above the mundane maps; one more takes seconds in debug).
                let general = k % 3 == 0;
                let input = random_schematic(&mut rng, general);
                for e in 0..=if general { 0 } else { 2 } {
                    let expected = solve_naive(&input, e);
                    assert_eq!(solve(&input, e), expected, "{e} expansions:\n{input}");
                    found += usize::from(expected.is_some());
                }
            }
            assert!(found > 40, "too few schematics with a crossing: {found}");
        }

        #[test]
        fn test_example_keeps_one_port_per_side() {
            // The hierarchical method is fast only because blocks keep very few live ports;
            // on the example (as on the real input) it is at most one per side on every level.
            let s = parse(&read_file("examples", super::super::DAY));
            let mut level: Vec<Summary> = s.mundane.iter().map(|m| mundane_summary(m)).collect();
            let mut side = s.mundane[0].len() as u64;
            for _ in 0..=EXPANSIONS {
                level = s
                    .templates
                    .iter()
                    .map(|t| compose(t, &level, side))
                    .collect();
                side *= s.templates[0].len() as u64;
                for summary in &level {
                    for d in [N, E, S, W] {
                        assert!(summary.ports.iter().filter(|p| p.0 == d).count() <= 1);
                    }
                }
            }
        }

        #[test]
        fn test_no_crossing_is_none() {
            let walls = "Room \"T\":\n\nTT\nTT\n\n##\n##\n";
            assert_eq!(solve(walls, 0), None);
        }

        #[test]
        fn test_part_one() {
            let input = read_file("examples", super::super::DAY);
            assert_eq!(part_one_best(&input), Some(19472200));
        }

        #[test]
        fn test_small_expansions_match_naive() {
            use super::super::solve_naive;
            let input = read_file("examples", super::super::DAY);
            // 0 expansions: the 25 × 25 map from the statement (40 steps).
            assert_eq!(solve_naive(&input, 0), Some(40));
            for e in 0..=2 {
                assert_eq!(solve(&input, e), solve_naive(&input, e), "{e} expansions");
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::read_file;

    const CORRIDOR: &str =
        "Room \"T\":\nXXX\nTTT\nXXX\n#.#\n...\n#.#\n\nRoom \"X\":\nXXX\nXXX\nXXX\n#.#\n.#.\n#.#\n";

    #[test]
    fn test_part_one() {
        assert_eq!(part_one(&read_file("examples", DAY)), Some(19472200));
    }

    #[test]
    fn test_small_expansions_match_naive() {
        let input = read_file("examples", DAY);
        // 0 expansions: the 25 × 25 map from the statement.
        assert_eq!(solve_naive(&input, 0), Some(40));
        for e in 0..=2 {
            assert_eq!(solve(&input, e), solve_naive(&input, e), "{e} expansions");
        }
    }

    #[test]
    fn test_straight_corridor() {
        // Only the middle row of each block is open, a straight line 3^(e+2) cells wide.
        assert_eq!(solve(CORRIDOR, 0), Some(8));
        assert_eq!(solve(CORRIDOR, 2), Some(80));
        assert_eq!(solve_naive(CORRIDOR, 2), Some(80));
    }

    /// The door matrix of one mundane tile, given as rows of `#` and `.`.
    fn tile(rows: &[&str]) -> Result<Matrix, Error> {
        let plan: Vec<Vec<usize>> = rows
            .iter()
            .map(|row| {
                row.chars()
                    .map(|c| if c == '.' { FLOOR } else { WALL })
                    .collect()
            })
            .collect();
        block_matrix(&plan, &CELLS, rows.len())
    }

    #[test]
    fn test_a_tile_is_a_block_of_cells() {
        let cross = ["#.#", "...", "#.#"];
        assert_eq!(
            tile(&cross),
            Ok([
                [INF, 2, 2, 2],
                [2, INF, 2, 2],
                [2, 2, INF, 2],
                [2, 2, 2, INF]
            ])
        );
        // A walled middle door is unreachable; a dead-end opening off the middle leads nowhere.
        let walled = [
            "#.#.###", "###.###", "###.###", "###....", "###.###", "###.###", "###.###",
        ];
        let m = tile(&walled).unwrap();
        assert_eq!(
            (m[UP][DOWN], m[RIGHT][DOWN], m[LEFT][UP], m[LEFT][RIGHT]),
            (6, 6, INF, INF)
        );
    }

    #[test]
    fn test_side_doors_are_unsupported() {
        // Every tile is a cross: all border doors of the block connect to each other.
        let open = "Room \"T\":\nTTT\nTTT\nTTT\n#.#\n...\n#.#\n";
        assert_eq!(fewest_steps(open, 0), Err(Error::Unsupported));
        assert_eq!(part_one(open), None);
        // The naive walk still crosses it.
        assert_eq!(solve_naive(open, 0), Some(8));
        // An off-centre door: the corner cell links two border doors.
        assert_eq!(tile(&["#.#", "..#", "#.."]), Err(Error::Unsupported));
    }

    #[test]
    fn test_no_way_across() {
        let closed = "Room \"T\":\nTTT\nTTT\nTTT\n#.#\n.#.\n#.#\n";
        assert_eq!(fewest_steps(closed, 1), Err(Error::NoAnswer));
        assert_eq!(solve_naive(closed, 1), None);
        assert_eq!(fewest_steps("", 0), Err(Error::NoAnswer));
    }

    #[test]
    fn test_malformed_input() {
        let bad = [
            "Room \"T\":\nTTx\nTTT\nTTT\n#.#\n...\n#.#\n", // unknown room
            "Room \"t\":\nttt\nttt\nttt\n#.#\n...\n#.#\n", // no room T
            "Room \"T\":\nTTT\nTTT\nTTT\n#.#\n.x.\n#.#\n", // bad tile cell
            "Room \"T\":\n",                               // no diagrams
            "Room \"T\":\nTT\nTT\n..\n..\n",               // n even
            "Room \"T\":\nTTT\nTTT\nTT\n#.#\n...\n#.#\n",  // short row
            "TTT\nRoom \"T\":\nTTT\nTTT\nTTT\n#.#\n...\n#.#\n", // text before a room
        ];
        for input in bad {
            assert_eq!(fewest_steps(input, 0), Err(Error::Malformed), "{input}");
            assert_eq!(solve_naive(input, 0), None, "{input}");
        }
        // A second room with another n, and a repeated room.
        let other_n = format!("{CORRIDOR}Room \"Y\":\nY\n.\n");
        assert_eq!(fewest_steps(&other_n, 0), Err(Error::Malformed));
        let twice = format!("{CORRIDOR}{CORRIDOR}");
        assert_eq!(fewest_steps(&twice, 0), Err(Error::Malformed));
    }

    #[test]
    fn test_whitespace_is_tolerated() {
        let crlf = CORRIDOR.replace('\n', "\r\n");
        assert_eq!(solve(&format!("\r\n{crlf}\r\n\r\n"), 0), Some(8));
    }

    /// A random schematic: a walled room `W` plus 1–4 rooms (one of them `T`), with 5 × 5
    /// recursive diagrams and 5 × 5 tiles whose border is wall except an open door in
    /// the middle of each side, as in the puzzle, with random walls inside. With `guarded`, the
    /// outer ring of every diagram is `W` except its middle doors, so no block can be passed
    /// through a side door; otherwise the reference often refuses the layout.
    fn random_schematic(rng: &mut XorShift, guarded: bool) -> String {
        let mut names: Vec<char> = "Tabc".chars().take(1 + rng.below(4)).collect();
        names.push('W');
        let mut text = String::from("Room \"W\":\n");
        text += &"WWWWW\n".repeat(5);
        text += &"#####\n".repeat(5);
        for &name in &names[..names.len() - 1] {
            text += &format!("\nRoom \"{name}\":\n\n");
            for r in 0..5 {
                let row: String = (0..5)
                    .map(|c| {
                        let ring = r == 0 || r == 4 || c == 0 || c == 4;
                        let middle = r == 2 || c == 2;
                        if guarded && ring && !middle {
                            'W'
                        } else {
                            names[rng.below(names.len() - 1)]
                        }
                    })
                    .collect();
                text += &row;
                text.push('\n');
            }
            text.push('\n');
            let open = 70 + rng.below(31);
            for r in 0..5 {
                let row: String = (0..5)
                    .map(|c| {
                        let border = r == 0 || r == 4 || c == 0 || c == 4;
                        let door = (r == 2) != (c == 2);
                        if border && !door || !border && rng.below(100) >= open {
                            '#'
                        } else {
                            '.'
                        }
                    })
                    .collect();
                text += &row;
                text.push('\n');
            }
        }
        text
    }

    #[test]
    fn test_random_schematics_match_naive() {
        let mut rng = XorShift(0x1212_2026_0000_0001);
        let (mut solved, mut refused) = (0, 0);
        for k in 0..300 {
            let input = random_schematic(&mut rng, k % 4 != 0);
            for e in 0..=2 {
                let expected = solve_naive(&input, e);
                match fewest_steps(&input, e) {
                    Ok(steps) => {
                        assert_eq!(Some(steps), expected, "{e} expansions:\n{input}");
                        solved += 1;
                    }
                    Err(Error::NoAnswer) => assert_eq!(expected, None, "{e} expansions:\n{input}"),
                    Err(Error::Unsupported) => refused += 1,
                    Err(Error::Malformed) => panic!("generated input is malformed:\n{input}"),
                }
            }
        }
        assert!(solved > 100, "too few schematics with a crossing: {solved}");
        assert!(refused > 0, "the side-door refusal was never exercised");
    }
}
