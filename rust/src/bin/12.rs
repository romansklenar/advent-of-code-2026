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
