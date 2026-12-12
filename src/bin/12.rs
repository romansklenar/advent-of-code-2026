//! Day 12: Unfathomable Workshop. Algorithm, optimisations and measurements: `docs/day12.md`.
advent_of_code::solution!(12, 1);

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

/// Builds the block of `room` at `level` as a full map: level 0 is the mundane map, level
/// L the template of `room` filled with level L − 1 blocks. Only feasible for small levels:
/// the side is `m · n^level`.
pub fn build(s: &Schematic, room: usize, level: usize) -> Vec<Vec<bool>> {
    if level == 0 {
        return s.mundane[room].clone();
    }
    let n = s.templates[room].len();
    let parts: Vec<Vec<Vec<Vec<bool>>>> = s.templates[room]
        .iter()
        .map(|row| row.iter().map(|&r| build(s, r, level - 1)).collect())
        .collect();
    let side = parts[0][0].len();
    let mut map = vec![vec![false; side * n]; side * n];
    for (i, row) in parts.iter().enumerate() {
        for (j, part) in row.iter().enumerate() {
            for (r, line) in part.iter().enumerate() {
                map[i * side + r][j * side..(j + 1) * side].copy_from_slice(line);
            }
        }
    }
    map
}

/// Plain BFS from every empty cell of the left column to any empty cell of the right column,
/// level by level (one `bool` per cell instead of a distance: 47 MB instead of 376 MB for
/// the 6859 × 6859 map of one expansion).
pub fn crossing_bfs(map: &[Vec<bool>]) -> Option<u64> {
    let size = map.len();
    let mut seen = vec![false; size * size];
    let mut frontier: Vec<(usize, usize)> =
        (0..size).filter(|&r| map[r][0]).map(|r| (r, 0)).collect();
    for &(r, c) in &frontier {
        seen[r * size + c] = true;
    }
    let mut next = Vec::new();
    for steps in 0.. {
        if frontier.is_empty() {
            return None;
        }
        if frontier.iter().any(|&(_, c)| c == size - 1) {
            return Some(steps);
        }
        for &(r, c) in &frontier {
            for (nr, nc) in neighbours(r, c) {
                if nr < size && nc < size && map[nr][nc] && !seen[nr * size + nc] {
                    seen[nr * size + nc] = true;
                    next.push((nr, nc));
                }
            }
        }
        std::mem::swap(&mut frontier, &mut next);
        next.clear();
    }
    unreachable!()
}

/// The naive reference: builds the map after `expansions` recursive expansions (the start
/// template is level 1, every expansion adds one) and runs a plain BFS. Only for small
/// maps: on the real input one expansion already gives 6859 × 6859 cells, and the real
/// answer (8 expansions) would need a side of 19^10, so there is no `part_one_naive`.
pub fn solve_naive(input: &str, expansions: usize) -> Option<u64> {
    let s = parse(input);
    crossing_bfs(&build(&s, s.start, expansions + 1))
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

pub fn part_one(input: &str) -> Option<u64> {
    solve(input, EXPANSIONS)
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::read_file;

    /// A random schematic: 2–5 rooms (one of them `T`) with 3 × 3 templates and 5 × 5
    /// mundane maps with random walls inside. With `general` the border is random too, so
    /// openings can be anywhere; otherwise it is wall except a door (open or not) in the
    /// middle of each side, as in the puzzle.
    fn random_schematic(rng: &mut XorShift, general: bool) -> String {
        let names: Vec<char> = "Tabcd".chars().take(2 + rng.below(4)).collect();
        let mut text = String::new();
        for &name in &names {
            text += &format!("Room \"{name}\":\n\n");
            for _ in 0..3 {
                let row: String = (0..3).map(|_| names[rng.below(names.len())]).collect();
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

    #[test]
    fn test_random_schematics_match_brute_force() {
        let mut rng = XorShift(0x1212_2026_0000_0001);
        let mut found = 0;
        for k in 0..300 {
            // Every third schematic has openings anywhere on the border: the number of
            // ports then grows with every level, so those stop at one expansion.
            let general = k % 3 == 0;
            let input = random_schematic(&mut rng, general);
            for e in 0..=if general { 1 } else { 2 } {
                let expected = solve_naive(&input, e);
                assert_eq!(solve(&input, e), expected, "{e} expansions:\n{input}");
                found += usize::from(expected.is_some());
            }
        }
        assert!(found > 100, "too few schematics with a crossing: {found}");
    }

    #[test]
    fn test_example_keeps_one_port_per_side() {
        // The hierarchical method is fast only because blocks keep very few live ports;
        // on the example (as on the real input) it is at most one per side on every level.
        let s = parse(&read_file("examples", DAY));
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
        assert_eq!(solve_naive(walls, 0), None);
    }

    #[test]
    fn test_part_one() {
        let input = read_file("examples", DAY);
        assert_eq!(part_one(&input), Some(19472200));
    }

    #[test]
    fn test_small_expansions_match_brute_force() {
        let input = read_file("examples", DAY);
        // 0 expansions: the 25 × 25 map from the statement (40 steps).
        assert_eq!(solve_naive(&input, 0), Some(40));
        for e in 0..=2 {
            assert_eq!(solve(&input, e), solve_naive(&input, e), "{e} expansions");
        }
    }
}
