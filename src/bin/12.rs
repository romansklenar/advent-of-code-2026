advent_of_code::solution!(12, 1);

use std::cmp::Reverse;
use std::collections::{BinaryHeap, VecDeque};

/// Recursive expansions asked for by the puzzle (the final map is the start room's template
/// expanded this many times and then deployed in mundane mode).
pub const EXPANSIONS: usize = 8;

/// The schematic: every room's template (names, as room indices) and its mundane map
/// (`true` = empty). All templates are `n × n`, all mundane maps `m × m`.
pub struct Schematic {
    pub names: Vec<u8>,
    pub templates: Vec<Vec<Vec<usize>>>,
    pub mundane: Vec<Vec<Vec<bool>>>,
}

impl Schematic {
    pub fn start(&self) -> usize {
        self.names.iter().position(|&n| n == b'T').expect("room T")
    }
}

pub fn parse(input: &str) -> Schematic {
    let mut names = Vec::new();
    let mut raw: Vec<(Vec<&str>, Vec<&str>)> = Vec::new();
    for block in input.split("Room \"").skip(1) {
        let (name, body) = block.split_once("\":").expect("room header");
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
        names,
        templates,
        mundane,
    }
}

/// Builds the whole map for `levels` expansions (template of `room`, expanded, then mundane).
/// Only feasible for small `levels`: the side is `m · n^(levels + 1)`.
pub fn build(s: &Schematic, room: usize, levels: usize) -> Vec<Vec<bool>> {
    if levels == usize::MAX {
        return s.mundane[room].clone();
    }
    let n = s.templates[room].len();
    let parts: Vec<Vec<Vec<Vec<bool>>>> = s.templates[room]
        .iter()
        .map(|row| {
            row.iter()
                .map(|&r| build(s, r, levels.wrapping_sub(1)))
                .collect()
        })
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

/// Plain BFS from every empty cell of the left column to any empty cell of the right column.
pub fn crossing_bfs(map: &[Vec<bool>]) -> Option<u64> {
    let size = map.len();
    let mut dist = vec![vec![u64::MAX; size]; size];
    let mut queue = VecDeque::new();
    for (r, row) in map.iter().enumerate() {
        if row[0] {
            dist[r][0] = 0;
            queue.push_back((r, 0));
        }
    }
    while let Some((r, c)) = queue.pop_front() {
        if c == size - 1 {
            return Some(dist[r][c]);
        }
        let d = dist[r][c] + 1;
        for (nr, nc) in [
            (r.wrapping_sub(1), c),
            (r + 1, c),
            (r, c.wrapping_sub(1)),
            (r, c + 1),
        ] {
            if nr < size && nc < size && map[nr][nc] && dist[nr][nc] == u64::MAX {
                dist[nr][nc] = d;
                queue.push_back((nr, nc));
            }
        }
    }
    None
}

/// Builds the map with `expansions` recursive expansions and runs a plain BFS.
pub fn solve_naive(input: &str, expansions: usize) -> Option<u64> {
    let s = parse(input);
    // `expansions` recursive expansions of the start template, then mundane: the template
    // itself is expanded `expansions` times, i.e. `build(.., expansions)` levels of templates.
    crossing_bfs(&build(&s, s.start(), expansions))
}

/// Only small maps: on the real input one expansion already gives 6859 × 6859 cells.
pub fn part_one_naive(input: &str) -> Option<u64> {
    solve_naive(input, EXPANSIONS)
}

// --- Hierarchical solution -------------------------------------------------------------

const N: u8 = 0;
const E: u8 = 1;
const S: u8 = 2;
const W: u8 = 3;

/// A block (a room's template expanded some number of times, or a mundane room) as seen
/// from outside: the cells on its border that a path can use to pass through it
/// (`ports`: side and position along that side) and the shortest distances between them
/// inside the block (`u64::MAX` = not connected).
#[derive(Clone, Debug)]
pub struct Summary {
    pub size: u64,
    pub ports: Vec<(u8, u64)>,
    pub dist: Vec<Vec<u64>>,
}

/// A mundane room: its border openings and BFS distances between them.
fn mundane_summary(map: &[Vec<bool>]) -> Summary {
    let m = map.len();
    let mut openings = Vec::new();
    for k in 0..m {
        for (side, (r, c)) in [(N, (0, k)), (E, (k, m - 1)), (S, (m - 1, k)), (W, (k, 0))] {
            // A corner cell is a port of both of its sides (distance 0 between them).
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
                for (nr, nc) in [
                    (r.wrapping_sub(1), c),
                    (r + 1, c),
                    (r, c.wrapping_sub(1)),
                    (r, c + 1),
                ] {
                    if nr < m && nc < m && map[nr][nc] && d[nr][nc] == u64::MAX {
                        d[nr][nc] = d[r][c] + 1;
                        queue.push_back((nr, nc));
                    }
                }
            }
            openings.iter().map(|&(_, _, (r, c))| d[r][c]).collect()
        })
        .collect();
    prune(Summary {
        size: m as u64,
        ports: openings.iter().map(|&(side, pos, _)| (side, pos)).collect(),
        dist,
    })
}

/// Drops ports that lead to no other port: no path can pass through them.
fn prune(s: Summary) -> Summary {
    let keep: Vec<usize> = (0..s.ports.len())
        .filter(|&a| (0..s.ports.len()).any(|b| a != b && s.dist[a][b] != u64::MAX))
        .collect();
    Summary {
        size: s.size,
        ports: keep.iter().map(|&a| s.ports[a]).collect(),
        dist: keep
            .iter()
            .map(|&a| keep.iter().map(|&b| s.dist[a][b]).collect())
            .collect(),
    }
}

/// The summary of a template of `n × n` child blocks: a graph whose nodes are all child
/// ports, with the children's internal distances and 1-step links between facing ports of
/// neighbouring children; Dijkstra from every port on the outer border.
fn compose(template: &[Vec<usize>], child: &[Summary]) -> Summary {
    let n = template.len();
    let side = child[template[0][0]].size;
    // First node id of each child cell.
    let mut first = vec![vec![0; n]; n];
    let mut total = 0;
    for i in 0..n {
        for j in 0..n {
            first[i][j] = total;
            total += child[template[i][j]].ports.len();
        }
    }
    let mut adj: Vec<Vec<(usize, u64)>> = vec![Vec::new(); total];
    let mut border = Vec::new(); // (node, side, position on the block's side)
    for i in 0..n {
        for j in 0..n {
            let here = &child[template[i][j]];
            for (a, &(sa, pa)) in here.ports.iter().enumerate() {
                let u = first[i][j] + a;
                for (b, &d) in here.dist[a].iter().enumerate() {
                    if d != u64::MAX && a != b {
                        adj[u].push((first[i][j] + b, d));
                    }
                }
                // The facing neighbour and its port on the opposite side.
                let neighbour = match sa {
                    N if i > 0 => Some((i - 1, j, S)),
                    S if i + 1 < n => Some((i + 1, j, N)),
                    W if j > 0 => Some((i, j - 1, E)),
                    E if j + 1 < n => Some((i, j + 1, W)),
                    _ => None,
                };
                match neighbour {
                    Some((ni, nj, sb)) => {
                        let there = &child[template[ni][nj]];
                        if let Some(b) = there.ports.iter().position(|&p| p == (sb, pa)) {
                            adj[u].push((first[ni][nj] + b, 1));
                        }
                    }
                    None => {
                        let offset = if sa == N || sa == S { j } else { i } as u64 * side;
                        border.push((u, sa, offset + pa));
                    }
                }
            }
        }
    }
    let mut dist = vec![vec![u64::MAX; border.len()]; border.len()];
    let mut best = vec![u64::MAX; total];
    let mut heap = BinaryHeap::new();
    for (a, &(src, _, _)) in border.iter().enumerate() {
        best.fill(u64::MAX);
        best[src] = 0;
        heap.push(Reverse((0, src)));
        while let Some(Reverse((d, u))) = heap.pop() {
            if d > best[u] {
                continue;
            }
            for &(v, w) in &adj[u] {
                if d + w < best[v] {
                    best[v] = d + w;
                    heap.push(Reverse((d + w, v)));
                }
            }
        }
        for (b, &(dst, _, _)) in border.iter().enumerate() {
            dist[a][b] = best[dst];
        }
    }
    prune(Summary {
        size: side * n as u64,
        ports: border.iter().map(|&(_, s, p)| (s, p)).collect(),
        dist,
    })
}

/// Shortest crossing from the left to the right side of the start room expanded
/// `expansions` times, from summaries built level by level for every room type.
pub fn solve(input: &str, expansions: usize) -> Option<u64> {
    let s = parse(input);
    let mut level: Vec<Summary> = s.mundane.iter().map(|m| mundane_summary(m)).collect();
    // The start template is level 1; each recursive expansion adds a level.
    for _ in 0..=expansions {
        level = s.templates.iter().map(|t| compose(t, &level)).collect();
    }
    let top = &level[s.start()];
    let mut best = None;
    for (a, &(sa, _)) in top.ports.iter().enumerate() {
        for (b, &(sb, _)) in top.ports.iter().enumerate() {
            if sa == W && sb == E && top.dist[a][b] != u64::MAX {
                best = Some(best.map_or(top.dist[a][b], |x: u64| x.min(top.dist[a][b])));
            }
        }
    }
    best
}

pub fn part_one(input: &str) -> Option<u64> {
    solve(input, EXPANSIONS)
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::template::read_file;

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
