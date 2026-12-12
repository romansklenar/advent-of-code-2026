//! Day 10: Icy Expanse. Algorithm, optimisations and measurements: `docs/day10.md`.
advent_of_code::solution!(10);

use advent_of_code::fx::{FxHashMap, FxHashSet};

/// One region: the grid rows, robot and shelter positions as flat indices.
pub struct Region {
    pub width: usize,
    pub cells: Vec<u8>,
    pub robots: Vec<usize>,
    pub shelters: Vec<usize>,
}

/// Regions are separated by blank lines (also with `\r\n` line endings). Every region
/// must be a rectangle walled in by `#` (the BFS steps by index arithmetic); malformed
/// input panics with a message.
pub fn parse(input: &str) -> Vec<Region> {
    let mut regions = Vec::new();
    let mut rows: Vec<&[u8]> = Vec::new();
    for line in input.lines().chain([""]) {
        if !line.is_empty() {
            rows.push(line.as_bytes());
        } else if !rows.is_empty() {
            regions.push(region(&rows));
            rows.clear();
        }
    }
    regions
}

fn region(rows: &[&[u8]]) -> Region {
    let width = rows[0].len();
    assert!(
        rows.iter().all(|r| r.len() == width),
        "rows of different lengths"
    );
    let walled = |r: &[u8]| r.iter().all(|&b| b == b'#');
    assert!(
        walled(rows[0])
            && walled(rows[rows.len() - 1])
            && rows.iter().all(|r| r[0] == b'#' && r[width - 1] == b'#'),
        "region is not walled in by '#'"
    );
    let cells: Vec<u8> = rows.concat();
    let find = |ch| {
        cells
            .iter()
            .enumerate()
            .filter(|&(_, &b)| b == ch)
            .map(|(i, _)| i)
            .collect()
    };
    Region {
        width,
        robots: find(b'@'),
        shelters: find(b'S'),
        cells,
    }
}

/// The four neighbours of a cell, in direction order up, down, left, right (part two's
/// move tables use the same order).
fn neighbours(cell: usize, width: usize) -> [usize; 4] {
    [cell - width, cell + width, cell - 1, cell + 1]
}

/// BFS from `start` into `dist` (must be `u32::MAX` wherever it is not yet visited);
/// `order` receives the visited cells in order of distance, `start` first.
fn bfs(region: &Region, start: usize, dist: &mut [u32], order: &mut Vec<usize>) {
    order.clear();
    order.push(start);
    dist[start] = 0;
    let mut head = 0;
    while head < order.len() {
        let cell = order[head];
        head += 1;
        for next in neighbours(cell, region.width) {
            if region.cells[next] != b'#' && dist[next] == u32::MAX {
                dist[next] = dist[cell] + 1;
                order.push(next);
            }
        }
    }
}

/// BFS distances from `start` to every cell (`u32::MAX` = unreachable).
pub fn distances(region: &Region, start: usize) -> Vec<u32> {
    let mut dist = vec![u32::MAX; region.cells.len()];
    bfs(region, start, &mut dist, &mut Vec::new());
    dist
}

/// Cheapest assignment of robots to distinct shelters, ignoring that robots block each
/// other (bitmask DP over the shelters already taken). `None` if impossible.
pub fn min_assignment(region: &Region) -> Option<u64> {
    let cost: Vec<Vec<u32>> = region
        .robots
        .iter()
        .map(|&r| {
            let d = distances(region, r);
            region.shelters.iter().map(|&s| d[s]).collect()
        })
        .collect();
    assign(&cost)
}

pub fn part_one_naive(input: &str) -> Option<u64> {
    parse(input).iter().map(min_assignment).product()
}

/// Cheapest assignment for a cost matrix (`u32::MAX` = unreachable): bitmask DP over
/// the shelters already taken, robot `k` takes a shelter when `k` bits are set.
fn assign(cost: &[Vec<u32>]) -> Option<u64> {
    let n = cost.first().map_or(0, Vec::len);
    assert!(n <= 24, "{n} shelters are too many for the bitmask DP");
    let mut best = vec![u64::MAX; 1 << n];
    best[0] = 0;
    for mask in 0..1usize << n {
        let robot = mask.count_ones() as usize;
        if best[mask] == u64::MAX || robot >= cost.len() {
            continue;
        }
        for (s, &c) in cost[robot].iter().enumerate() {
            if mask & 1 << s == 0 && c != u32::MAX {
                let next = mask | 1 << s;
                best[next] = best[next].min(best[mask] + c as u64);
            }
        }
    }
    (0..1usize << n)
        .filter(|m| m.count_ones() as usize == cost.len())
        .map(|m| best[m])
        .min()
        .filter(|&b| b != u64::MAX)
}

/// Like [`min_assignment`], but split by maze component: robots in different components
/// never compete for a shelter, so each component gets its own (tiny) DP. One distance
/// buffer is reused for every robot's BFS and reset only where it was written.
pub fn min_assignment_split(region: &Region) -> Option<u64> {
    let mut dist = vec![u32::MAX; region.cells.len()];
    let mut order = Vec::new();
    // Component key (first reachable shelter) -> cost rows over that component's shelters.
    let mut groups: Vec<(usize, Vec<Vec<u32>>)> = Vec::new();
    for &start in &region.robots {
        bfs(region, start, &mut dist, &mut order);
        let key = region.shelters.iter().position(|&s| dist[s] != u32::MAX)?;
        let row = region
            .shelters
            .iter()
            .map(|&s| dist[s])
            .filter(|&d| d != u32::MAX)
            .collect();
        match groups.iter_mut().find(|g| g.0 == key) {
            Some(group) => group.1.push(row),
            None => groups.push((key, vec![row])),
        }
        for &cell in &order {
            dist[cell] = u32::MAX;
        }
    }
    groups.iter().map(|(_, cost)| assign(cost)).sum()
}

pub fn part_one(input: &str) -> Option<u64> {
    parse(input).iter().map(min_assignment_split).product()
}

/// Part two's per-robot model: the cells of the robot's own maze component, numbered by
/// distance from the robot (so the robot is local cell 0), the move table
/// `step[cell * 4 + dir]` and which local cells are shelters.
#[derive(PartialEq)]
pub struct Robot {
    pub step: Vec<u16>,
    pub shelter: Vec<bool>,
    pub bits: u32,
}

/// Builds one `Robot` per robot. Panics when two robots share a maze component: they
/// could block each other, which this model does not handle. A robot without a shelter is
/// fine here; the searches then return `None` (no solution).
pub fn robots(region: &Region) -> Vec<Robot> {
    let mut dist = vec![u32::MAX; region.cells.len()];
    let mut order = Vec::new();
    region
        .robots
        .iter()
        .map(|&start| {
            dist.fill(u32::MAX);
            bfs(region, start, &mut dist, &mut order);
            assert!(
                order.iter().filter(|&&c| region.cells[c] == b'@').count() == 1,
                "two robots share a maze component (not supported in part two)"
            );
            let mut local = vec![u16::MAX; region.cells.len()];
            for (i, &c) in order.iter().enumerate() {
                local[c] = u16::try_from(i).expect("maze component too large for u16 cells");
            }
            let mut step = Vec::with_capacity(order.len() * 4);
            for &c in &order {
                for next in neighbours(c, region.width) {
                    step.push(if region.cells[next] == b'#' {
                        local[c]
                    } else {
                        local[next]
                    });
                }
            }
            Robot {
                step,
                shelter: order.iter().map(|&c| region.cells[c] == b'S').collect(),
                bits: usize::BITS - (order.len() - 1).leading_zeros(),
            }
        })
        .collect()
}

/// Bit offset of every robot in the packed state; panics if the state needs > 128 bits.
fn offsets<'a>(robots: impl Iterator<Item = &'a Robot>) -> Vec<u32> {
    let mut used = 0;
    let offsets = robots
        .map(|r| {
            used += r.bits;
            used - r.bits
        })
        .collect();
    assert!(used <= 128, "state does not fit in a u128");
    offsets
}

/// Breadth-first search over the joint positions (packed into a `u128`): the fewest
/// broadcast instructions that put every robot on a shelter.
pub fn broadcast_naive(robots: &[Robot]) -> Option<u64> {
    let offsets = offsets(robots.iter());
    let done = |state: u128| {
        robots.iter().zip(&offsets).all(|(r, &o)| {
            let pos = (state >> o) as usize & ((1 << r.bits) - 1);
            r.shelter[pos]
        })
    };
    if done(0) {
        return Some(0);
    }
    let mut seen = FxHashSet::default();
    let mut frontier = vec![0u128];
    seen.insert(0u128);
    let mut depth = 0;
    while !frontier.is_empty() {
        depth += 1;
        let mut next = Vec::new();
        for &state in &frontier {
            for dir in 0..4 {
                let mut moved = 0u128;
                for (r, &o) in robots.iter().zip(&offsets) {
                    let pos = (state >> o) as usize & ((1 << r.bits) - 1);
                    moved |= (r.step[pos * 4 + dir] as u128) << o;
                }
                if seen.insert(moved) {
                    if done(moved) {
                        return Some(depth);
                    }
                    next.push(moved);
                }
            }
        }
        frontier = next;
    }
    None
}

/// Product over the regions of `solve(robots)`.
fn solve_two(input: &str, solve: impl Fn(&[Robot]) -> Option<u64>) -> Option<u64> {
    parse(input)
        .iter()
        .map(|region| solve(&robots(region)))
        .product()
}

pub fn part_two_naive(input: &str) -> Option<u64> {
    solve_two(input, broadcast_naive)
}

/// Distance from every local cell to the nearest shelter along the move graph
/// (reverse BFS from all shelters: a move is a function cell -> cell, so walk it
/// backwards). `u32::MAX` where no shelter can be reached.
pub fn to_shelter(robot: &Robot) -> Vec<u32> {
    let n = robot.shelter.len();
    let mut reverse = vec![Vec::new(); n];
    for (i, &to) in robot.step.iter().enumerate() {
        reverse[to as usize].push(i / 4);
    }
    let mut dist = vec![u32::MAX; n];
    let mut queue: Vec<usize> = (0..n).filter(|&c| robot.shelter[c]).collect();
    for &c in &queue {
        dist[c] = 0;
    }
    let mut head = 0;
    while head < queue.len() {
        let cell = queue[head];
        head += 1;
        for &from in &reverse[cell] {
            if dist[from] == u32::MAX {
                dist[from] = dist[cell] + 1;
                queue.push(from);
            }
        }
    }
    dist
}

/// Robots with an identical maze (same move table and shelters) move identically,
/// so only one of each kind needs to be tracked.
fn distinct(robots: &[Robot]) -> Vec<&Robot> {
    let mut kinds: Vec<&Robot> = Vec::new();
    for robot in robots {
        if !kinds.contains(&robot) {
            kinds.push(robot);
        }
    }
    kinds
}

/// IDA*: depth-first search with an increasing length limit. The lower bound is the
/// largest remaining distance of any robot (one instruction moves each robot at most one
/// step). `failed[state]` remembers the largest budget a state is known to fail with.
/// The state is packed into a `u128` (`bits` per robot). Submitted version of part two,
/// kept for comparison: it repeats the search for every limit, which is slow when the
/// answer is far above the first bound (one region needs 469 instructions), and when every
/// robot can reach a shelter but never all at once, it raises the limit forever.
pub fn broadcast_ida(robots: &[&Robot]) -> Option<u64> {
    let search = Search::new(robots);
    let mut limit = search.bound(0);
    if limit == u32::MAX {
        return None;
    }
    let mut failed = FxHashMap::default();
    while !search.dfs(0, limit, &mut failed) {
        limit += 1;
    }
    Some(limit as u64)
}

struct SearchRobot<'a> {
    dist: Vec<u32>,
    step: &'a [u16],
    offset: u32,
    mask: u128,
}

struct Search<'a> {
    robots: Vec<SearchRobot<'a>>,
    bits: u32,
}

impl<'a> Search<'a> {
    fn new(robots: &[&'a Robot]) -> Self {
        let offsets = offsets(robots.iter().copied());
        let robots: Vec<SearchRobot> = robots
            .iter()
            .zip(offsets)
            .map(|(r, offset)| SearchRobot {
                dist: to_shelter(r),
                step: &r.step,
                offset,
                mask: (1 << r.bits) - 1,
            })
            .collect();
        let bits = robots.last().map_or(0, |r| r.offset + r.mask.count_ones());
        Search { robots, bits }
    }

    /// The state after broadcasting `dir`.
    fn step(&self, state: u128, dir: usize) -> u128 {
        self.step_bound(state, dir).0
    }

    /// The state after broadcasting `dir` and its lower bound, in one pass over the robots.
    fn step_bound(&self, state: u128, dir: usize) -> (u128, u32) {
        let mut moved = 0;
        let mut bound = 0;
        for r in &self.robots {
            let pos = r.step[(state >> r.offset & r.mask) as usize * 4 + dir];
            moved |= (pos as u128) << r.offset;
            bound = bound.max(r.dist[pos as usize]);
        }
        (moved, bound)
    }

    fn bound(&self, state: u128) -> u32 {
        self.robots
            .iter()
            .map(|r| r.dist[(state >> r.offset & r.mask) as usize])
            .max()
            .unwrap_or(0)
    }

    /// Can every robot reach its shelter within `budget` more instructions?
    fn dfs(&self, state: u128, budget: u32, failed: &mut FxHashMap<u128, u32>) -> bool {
        let bound = self.bound(state);
        if bound == 0 {
            return true;
        }
        if bound > budget || failed.get(&state).is_some_and(|&b| b >= budget) {
            return false;
        }
        for dir in 0..4 {
            let moved = self.step(state, dir);
            if moved != state && self.dfs(moved, budget - 1, failed) {
                return true;
            }
        }
        failed.insert(state, budget);
        false
    }
}

/// Largest packed state (in bits) whose `best` table is a plain array (16 MB at 22 bits);
/// larger states use a hash map.
const DENSE_BITS: u32 = 22;

/// A*'s table of the fewest instructions found per state.
enum Best {
    Dense(Vec<u32>),
    Sparse(FxHashMap<u128, u32>),
}

impl Best {
    fn get(&self, state: u128) -> u32 {
        match self {
            Best::Dense(table) => table[state as usize],
            Best::Sparse(map) => map.get(&state).copied().unwrap_or(u32::MAX),
        }
    }

    /// Records `g` for `state` if it is better than what is known; true if it was.
    fn improve(&mut self, state: u128, g: u32) -> bool {
        let slot = match self {
            Best::Dense(table) => &mut table[state as usize],
            Best::Sparse(map) => map.entry(state).or_insert(u32::MAX),
        };
        let better = g < *slot;
        if better {
            *slot = g;
        }
        better
    }
}

/// A* with a bucket queue: f = g + h is a small integer, so `buckets[f]` holds the states
/// to expand with that estimate; `best` is the fewest instructions found per state.
pub fn broadcast_astar(robots: &[&Robot]) -> Option<u64> {
    let search = Search::new(robots);
    let start_h = search.bound(0);
    if start_h == u32::MAX {
        return None;
    }
    let mut best = if search.bits <= DENSE_BITS {
        Best::Dense(vec![u32::MAX; 1 << search.bits])
    } else {
        Best::Sparse(FxHashMap::default())
    };
    best.improve(0, 0);
    let mut buckets: Vec<Vec<(u128, u32)>> = vec![Vec::new(); start_h as usize + 1];
    buckets[start_h as usize].push((0, 0));
    let mut f = start_h as usize;
    while f < buckets.len() {
        while let Some((state, g)) = buckets[f].pop() {
            if best.get(state) < g {
                continue;
            }
            // h = f - g, so the goal (h = 0) is reached when g = f.
            if g as usize == f {
                return Some(g as u64);
            }
            for dir in 0..4 {
                let (moved, h) = search.step_bound(state, dir);
                if h == u32::MAX || !best.improve(moved, g + 1) {
                    continue;
                }
                let nf = (g + 1 + h) as usize;
                if nf >= buckets.len() {
                    buckets.resize(nf + 1, Vec::new());
                }
                buckets[nf].push((moved, g + 1));
            }
        }
        f += 1;
    }
    None
}

/// Part two with the submitted IDA* (benchmark comparison only: see [`broadcast_ida`]).
pub fn part_two_ida(input: &str) -> Option<u64> {
    solve_two(input, |robots| broadcast_ida(&distinct(robots)))
}

/// Fewest broadcast instructions for one region (A* over the distinct robots).
pub fn broadcast(robots: &[Robot]) -> Option<u64> {
    broadcast_astar(&distinct(robots))
}

pub fn part_two(input: &str) -> Option<u64> {
    solve_two(input, broadcast)
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::read_file;

    /// A random tree maze (randomised DFS) of `h × w` rooms: `2h + 1` rows of `2w + 1`
    /// characters, rooms on odd coordinates, walls `#`.
    fn maze(rng: &mut XorShift, h: usize, w: usize) -> Vec<Vec<u8>> {
        let mut grid = vec![vec![b'#'; 2 * w + 1]; 2 * h + 1];
        let mut seen = vec![vec![false; w]; h];
        let mut stack = vec![(0, 0)];
        seen[0][0] = true;
        grid[1][1] = b'.';
        while let Some(&(r, c)) = stack.last() {
            let mut next = Vec::new();
            if r > 0 && !seen[r - 1][c] {
                next.push((r - 1, c));
            }
            if r + 1 < h && !seen[r + 1][c] {
                next.push((r + 1, c));
            }
            if c > 0 && !seen[r][c - 1] {
                next.push((r, c - 1));
            }
            if c + 1 < w && !seen[r][c + 1] {
                next.push((r, c + 1));
            }
            if next.is_empty() {
                stack.pop();
                continue;
            }
            let (nr, nc) = next[rng.below(next.len())];
            seen[nr][nc] = true;
            grid[2 * nr + 1][2 * nc + 1] = b'.';
            grid[r + nr + 1][c + nc + 1] = b'.';
            stack.push((nr, nc));
        }
        grid
    }

    /// Puts `k` robots and `k` shelters on distinct random path cells of a maze.
    fn populate(rng: &mut XorShift, grid: &mut [Vec<u8>], k: usize) {
        let mut cells: Vec<(usize, usize)> = (0..grid.len())
            .flat_map(|r| (0..grid[0].len()).map(move |c| (r, c)))
            .filter(|&(r, c)| grid[r][c] == b'.')
            .collect();
        rng.shuffle(&mut cells);
        for (i, &(r, c)) in cells.iter().take(2 * k).enumerate() {
            grid[r][c] = if i < k { b'@' } else { b'S' };
        }
    }

    /// Mazes of the same height side by side (sharing the wall column) as one region.
    fn region(mazes: &[Vec<Vec<u8>>]) -> String {
        let mut out = String::new();
        for r in 0..mazes[0].len() {
            for (i, m) in mazes.iter().enumerate() {
                let row = if i == 0 { &m[r][..] } else { &m[r][1..] };
                out.push_str(std::str::from_utf8(row).unwrap());
            }
            out.push('\n');
        }
        out
    }

    /// Random inputs of 1–3 regions; `per_maze` robots per maze component.
    fn random_input(rng: &mut XorShift, per_maze: impl Fn(&mut XorShift) -> usize) -> String {
        let regions: Vec<String> = (0..1 + rng.below(3))
            .map(|_| {
                let h = 1 + rng.below(4);
                let mazes: Vec<_> = (0..1 + rng.below(4))
                    .map(|_| {
                        let w = 1 + rng.below(4);
                        let mut m = maze(rng, h, w);
                        // A maze of h * w rooms has 2hw - 1 path cells; each robot
                        // needs a shelter cell too (a one-room maze gets no robot).
                        let k = per_maze(rng).min((2 * h * w - 1) / 2);
                        populate(rng, &mut m, k);
                        m
                    })
                    .collect();
                region(&mazes)
            })
            .collect();
        regions.join("\n")
    }

    #[test]
    fn test_part_one_split_matches_naive() {
        let mut rng = XorShift(0x1010_2026_0000_0001);
        for _ in 0..300 {
            let input = random_input(&mut rng, |rng| 1 + rng.below(3));
            assert_eq!(part_one(&input), part_one_naive(&input), "{input}");
        }
    }

    #[test]
    fn test_part_two_versions_agree() {
        let mut rng = XorShift(0x1010_2026_0000_0002);
        for _ in 0..200 {
            let input = random_input(&mut rng, |_| 1);
            // Broadcasting can be impossible (two mazes that never line up), so `None`
            // is a valid answer here; the versions only have to agree.
            let expected = part_two_naive(&input);
            assert_eq!(part_two(&input), expected, "{input}");
            for region in parse(&input) {
                let robots = robots(&region);
                let kinds = distinct(&robots);
                // IDA* cannot tell "impossible" from "longer": only run it when solvable.
                if let Some(expected) = broadcast_naive(&robots) {
                    assert_eq!(broadcast_ida(&kinds), Some(expected), "{input}");
                }
            }
        }
    }

    #[test]
    fn test_identical_mazes_count_once() {
        let mut rng = XorShift(3);
        let mut m = maze(&mut rng, 3, 3);
        populate(&mut rng, &mut m, 1);
        let input = region(&[m.clone(), m.clone(), m]);
        let robots = robots(&parse(&input)[0]);
        assert_eq!(distinct(&robots).len(), 1);
        assert_eq!(part_two(&input), part_two_naive(&input));
        // Part one adds the three identical walks.
        let single = part_one(&input).unwrap();
        assert_eq!(single % 3, 0);
    }

    #[test]
    fn test_crlf_and_robotless_regions() {
        let example = read_file("examples", DAY);
        let crlf = example.replace('\n', "\r\n");
        assert_eq!(part_one(&crlf), Some(48384));
        // A region without robots needs 0 instructions, so the product is 0.
        let extra = format!("{example}\n#####\n#S..#\n#####\n");
        assert_eq!(part_one(&extra), Some(0));
        assert_eq!(part_two(&extra), Some(0));
        assert_eq!(part_two_naive(&extra), Some(0));
    }

    #[test]
    #[should_panic(expected = "not walled in")]
    fn test_open_border_panics() {
        part_one("#.#\n#@#\n#S#\n");
    }

    #[test]
    #[should_panic(expected = "rows of different lengths")]
    fn test_ragged_region_panics() {
        part_one("####\n#@S#\n###\n");
    }

    #[test]
    #[should_panic(expected = "two robots share a maze component")]
    fn test_shared_component_is_not_supported_in_part_two() {
        // Two robots in one maze could block each other: part two refuses.
        part_two("#####\n#@.@#\n#S#S#\n#####\n");
    }

    #[test]
    fn test_part_one_ignores_collisions_in_a_shared_component() {
        // Part one's model: assignment by distances (each robot walks to its own shelter).
        assert_eq!(part_one("#####\n#@.@#\n#S#S#\n#####\n"), Some(2));
    }

    #[test]
    fn test_several_shelters_and_none() {
        // One robot, two shelters in its maze: the nearer one counts.
        let two = "########\n#S.@..S#\n########\n";
        assert_eq!(part_two(two), Some(2));
        assert_eq!(part_two(two), part_two_naive(two));
        // A robot without a shelter has no solution.
        let none = "#####\n#@..#\n#####\n";
        assert_eq!(part_two(none), None);
        assert_eq!(part_two_naive(none), None);
        assert_eq!(part_two_ida(none), None);
    }

    #[test]
    fn test_part_one() {
        let regions = parse(&read_file("examples", DAY));
        let each: Vec<_> = regions.iter().map(min_assignment).collect();
        assert_eq!(each, vec![Some(28), Some(36), Some(48)]);
        assert_eq!(part_one(&read_file("examples", DAY)), Some(48384));
        assert_eq!(part_one_naive(&read_file("examples", DAY)), Some(48384));
    }

    #[test]
    fn test_part_two() {
        let regions = parse(&read_file("examples", DAY));
        let each: Vec<_> = regions
            .iter()
            .map(|r| broadcast_naive(&robots(r)))
            .collect();
        assert_eq!(each, vec![Some(21), Some(16), Some(34)]);
        let fast: Vec<_> = regions.iter().map(|r| broadcast(&robots(r))).collect();
        assert_eq!(fast, each);
        assert_eq!(part_two(&read_file("examples", DAY)), Some(21 * 16 * 34));
        assert_eq!(
            part_two_naive(&read_file("examples", DAY)),
            Some(21 * 16 * 34)
        );
    }
}
