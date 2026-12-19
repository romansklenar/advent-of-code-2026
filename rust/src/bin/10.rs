//! Day 10: Icy Expanse. Algorithm and measurements: `docs/day10.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): a flood fill gives
//! every robot its compartment; part one is the sum of each robot's nearest shelter, part two an
//! A* search over the joint positions with exact single-robot and small pair tables as the
//! heuristic. Two robots in one compartment are unsupported in both parts (`None`).
advent_of_code::solution!(10);

use std::collections::hash_map::Entry;
use std::collections::{HashMap, HashSet};

const WALL: u8 = b'#';
const ROBOT: u8 = b'@';
const SHELTER: u8 = b'S';

/// One region with a wall border all round, row by row in one vector. The border stands for
/// the outside of the diagram, and short rows are padded with walls, so a step from an open cell
/// never leaves the vector.
pub struct Region {
    width: usize,
    cells: Vec<u8>,
}

impl Region {
    /// The cell one step from `cell` in direction `d` (up, down, left, right), or `cell` itself
    /// when a wall is in the way.
    fn step(&self, cell: usize, d: usize) -> usize {
        let next = match d {
            0 => cell - self.width,
            1 => cell + self.width,
            2 => cell - 1,
            _ => cell + 1,
        };
        if self.cells[next] == WALL { cell } else { next }
    }

    fn robots(&self) -> impl Iterator<Item = usize> + '_ {
        (0..self.cells.len()).filter(|&cell| self.cells[cell] == ROBOT)
    }
}

/// Regions separated by blank lines; cells `#`, `.`, `@` and `S`. Any other character, or no
/// region at all, gives `None`.
pub fn parse(input: &str) -> Option<Vec<Region>> {
    let mut regions = Vec::new();
    let mut rows: Vec<&str> = Vec::new();
    for line in input.lines().chain([""]) {
        if !line.is_empty() {
            rows.push(line);
        } else if !rows.is_empty() {
            regions.push(region(&rows)?);
            rows.clear();
        }
    }
    (!regions.is_empty()).then_some(regions)
}

fn region(rows: &[&str]) -> Option<Region> {
    let width = rows.iter().map(|row| row.len()).max()? + 2;
    let mut cells = vec![WALL; width * (rows.len() + 2)];
    for (y, row) in rows.iter().enumerate() {
        for (x, byte) in row.bytes().enumerate() {
            if !matches!(byte, b'#' | b'.' | ROBOT | SHELTER) {
                return None;
            }
            cells[(y + 1) * width + x + 1] = byte;
        }
    }
    Some(Region { width, cells })
}

/// The product over the regions of `moves(region)`; `None` if any region has none or the
/// product overflows.
fn product(input: &str, moves: impl Fn(&Region) -> Option<u64>) -> Option<u64> {
    parse(input)?
        .iter()
        .try_fold(1u64, |product, region| product.checked_mul(moves(region)?))
}

/// The part of a region one robot can reach, renumbered `0..n` in BFS order from the robot (so
/// the robot starts on local cell 0). `next[c][d]` is where a move in direction `d` leads.
pub struct Compartment {
    next: Vec<[u32; 4]>,
    shelter: Vec<bool>,
    /// The BFS distance from the robot to its nearest shelter, if it has one.
    nearest: Option<u32>,
}

impl Compartment {
    fn len(&self) -> usize {
        self.next.len()
    }

    /// `prev[d][c]`: every local cell that a move in direction `d` takes to `c`.
    fn predecessors(&self) -> [Vec<Vec<u32>>; 4] {
        std::array::from_fn(|d| {
            let mut prev = vec![Vec::new(); self.len()];
            for (from, to) in self.next.iter().enumerate() {
                prev[to[d] as usize].push(from as u32);
            }
            prev
        })
    }
}

/// Flood-fills from every robot. `None` when a compartment holds a second robot: such robots
/// could block each other, which neither part models.
pub fn compartments(region: &Region) -> Option<Vec<Compartment>> {
    let mut result = Vec::new();
    for start in region.robots() {
        // The local number of every region cell reached so far.
        let mut local: Vec<Option<u32>> = vec![None; region.cells.len()];
        local[start] = Some(0);
        let mut cells = vec![start];
        let mut dist = vec![0u32];
        let mut nearest = None;
        let mut head = 0;
        while head < cells.len() {
            let cell = cells[head];
            if head > 0 && region.cells[cell] == ROBOT {
                return None;
            }
            if region.cells[cell] == SHELTER && nearest.is_none() {
                nearest = Some(dist[head]);
            }
            for d in 0..4 {
                let next = region.step(cell, d);
                if local[next].is_none() {
                    local[next] = Some(cells.len() as u32);
                    cells.push(next);
                    dist.push(dist[head] + 1);
                }
            }
            head += 1;
        }
        // Every neighbour of a reached cell was reached too, so each `local` here is set.
        let local_step = |cell, d| local[region.step(cell, d)].expect("reached");
        let next = cells
            .iter()
            .map(|&cell| std::array::from_fn(|d| local_step(cell, d)))
            .collect();
        let shelter = cells.iter().map(|&c| region.cells[c] == SHELTER).collect();
        result.push(Compartment {
            next,
            shelter,
            nearest,
        });
    }
    Some(result)
}

/// Robots in separate compartments never meet, so the fewest single moves are the sum of their
/// distances to the nearest shelter (`None` if a robot has no shelter).
fn single_moves(region: &Region) -> Option<u64> {
    compartments(region)?
        .iter()
        .try_fold(0u64, |sum, c| sum.checked_add(u64::from(c.nearest?)))
}

pub fn part_one(input: &str) -> Option<u64> {
    product(input, single_moves)
}

/// A pair table is built only when the two compartment sizes multiply to at most this; a larger
/// table would cost more than the search it saves.
const PAIR_LIMIT: usize = 4096;

/// A one-cell compartment that is a shelter: paired with a robot, it gives that robot's own
/// distances.
fn always_sheltered() -> Compartment {
    Compartment {
        next: vec![[0; 4]],
        shelter: vec![true],
        nearest: Some(0),
    }
}

/// The exact number of broadcasts from every joint position of two robots alone until both stand
/// on a shelter (`None`: never), by a backward BFS from all sheltered pairs. Index:
/// `pa * b.len() + pb`.
fn pair_distances(a: &Compartment, b: &Compartment) -> Vec<Option<u32>> {
    let (prev_a, prev_b) = (a.predecessors(), b.predecessors());
    let nb = b.len();
    let mut dist = vec![None; a.len() * nb];
    let mut queue = Vec::new();
    for pa in 0..a.len() {
        for pb in 0..nb {
            if a.shelter[pa] && b.shelter[pb] {
                dist[pa * nb + pb] = Some(0);
                queue.push((pa, pb));
            }
        }
    }
    let mut head = 0;
    while head < queue.len() {
        let (pa, pb) = queue[head];
        head += 1;
        let next = dist[pa * nb + pb].map(|d| d + 1);
        for d in 0..4 {
            for &qa in &prev_a[d][pa] {
                for &qb in &prev_b[d][pb] {
                    let (qa, qb) = (qa as usize, qb as usize);
                    if dist[qa * nb + qb].is_none() {
                        dist[qa * nb + qb] = next;
                        queue.push((qa, qb));
                    }
                }
            }
        }
    }
    dist
}

/// One sub-problem of the heuristic with its exact distances: robot `a` alone (`b == None`,
/// indexed by its position) or the pair `a`, `b` (indexed as in [`pair_distances`]).
struct Term {
    a: usize,
    /// The second robot and its compartment size.
    b: Option<(usize, usize)>,
    dist: Vec<Option<u32>>,
}

/// The heuristic is the largest exact distance of a sub-problem: every robot alone, and every
/// pair of robots with a small table. Each is a lower bound that one broadcast changes by at most
/// one, so their maximum is consistent. It is 0 only when every robot stands on a shelter.
struct Heuristic {
    terms: Vec<Term>,
}

impl Heuristic {
    fn new(comps: &[Compartment]) -> Self {
        let home = always_sheltered();
        let mut terms = Vec::new();
        for (a, comp) in comps.iter().enumerate() {
            let dist = pair_distances(comp, &home);
            terms.push(Term { a, b: None, dist });
        }
        for a in 0..comps.len() {
            for b in a + 1..comps.len() {
                if comps[a].len() * comps[b].len() <= PAIR_LIMIT {
                    let dist = pair_distances(&comps[a], &comps[b]);
                    terms.push(Term {
                        a,
                        b: Some((b, comps[b].len())),
                        dist,
                    });
                }
            }
        }
        Heuristic { terms }
    }

    /// The estimate at the joint positions `pos`; `None` when some robots can never finish.
    fn estimate(&self, pos: &[u32]) -> Option<u32> {
        let mut best = 0;
        for term in &self.terms {
            let index = match term.b {
                None => pos[term.a] as usize,
                Some((b, nb)) => pos[term.a] as usize * nb + pos[b] as usize,
            };
            best = best.max(term.dist[index]?);
        }
        Some(best)
    }
}

/// Packs the joint positions into one `u64`: each robot's local cell sits in a bit field of its
/// own, just wide enough for its compartment.
struct Layout {
    shifts: Vec<u32>,
    masks: Vec<u64>,
}

impl Layout {
    /// `None` when the fields do not fit 64 bits.
    fn new(comps: &[Compartment]) -> Option<Self> {
        let (mut shifts, mut masks, mut bits) = (Vec::new(), Vec::new(), 0u32);
        for comp in comps {
            let width = usize::BITS - (comp.len() - 1).leading_zeros();
            shifts.push(bits);
            masks.push((1u64 << width) - 1);
            bits += width;
        }
        (bits <= 64).then_some(Layout { shifts, masks })
    }

    fn pack(&self, pos: &[u32]) -> u64 {
        pos.iter()
            .zip(&self.shifts)
            .fold(0, |state, (&p, &shift)| state | u64::from(p) << shift)
    }

    fn unpack(&self, state: u64, pos: &mut [u32]) {
        for (i, p) in pos.iter_mut().enumerate() {
            *p = (state >> self.shifts[i] & self.masks[i]) as u32;
        }
    }
}

/// Fewest broadcast moves for one region: A* over the joint positions. `f = g + h` is a small
/// integer, so the queue is one stack per `f` (deeper states first among equal `f`). The
/// heuristic is consistent, so the first goal popped is optimal.
fn broadcast_moves(region: &Region) -> Option<u64> {
    let comps = compartments(region)?;
    if comps.is_empty() {
        return Some(0);
    }
    let layout = Layout::new(&comps)?;
    let heuristic = Heuristic::new(&comps);
    // Every robot starts on its local cell 0, so the start state is 0.
    let mut pos = vec![0u32; comps.len()];
    let mut next = pos.clone();
    let mut best: HashMap<u64, u32> = HashMap::from([(0, 0)]);
    let mut buckets: Vec<Vec<(u64, u32)>> = Vec::new();
    let push = |buckets: &mut Vec<Vec<(u64, u32)>>, state, g, f: u32| {
        let f = f as usize;
        if buckets.len() <= f {
            buckets.resize(f + 1, Vec::new());
        }
        buckets[f].push((state, g));
    };
    push(&mut buckets, 0, 0, heuristic.estimate(&pos)?);
    let mut f = 0;
    while f < buckets.len() {
        let Some((state, g)) = buckets[f].pop() else {
            f += 1;
            continue;
        };
        if best[&state] < g {
            continue; // reached more cheaply since it was queued
        }
        if f as u32 == g {
            return Some(u64::from(g)); // h = 0: every robot stands on a shelter
        }
        layout.unpack(state, &mut pos);
        for d in 0..4 {
            for (i, comp) in comps.iter().enumerate() {
                next[i] = comp.next[pos[i] as usize][d];
            }
            let moved = layout.pack(&next);
            // A state that can never finish is recorded too, so it is estimated only once.
            let improved = match best.entry(moved) {
                Entry::Occupied(known) if *known.get() <= g + 1 => false,
                entry => {
                    entry.insert_entry(g + 1);
                    true
                }
            };
            if improved && let Some(h) = heuristic.estimate(&next) {
                push(&mut buckets, moved, g + 1, g + 1 + h);
            }
        }
    }
    None
}

pub fn part_two(input: &str) -> Option<u64> {
    product(input, broadcast_moves)
}

/// The robots of a region, checking the promise both naive versions rely on: no BFS from a
/// robot reaches another robot.
fn naive_robots(region: &Region) -> Option<Vec<usize>> {
    let robots: Vec<usize> = region.robots().collect();
    for &robot in &robots {
        let reached = naive_distances(region, robot);
        if reached
            .keys()
            .any(|&c| c != robot && region.cells[c] == ROBOT)
        {
            return None;
        }
    }
    Some(robots)
}

/// A plain grid BFS from `start`: every reachable cell with its distance.
fn naive_distances(region: &Region, start: usize) -> HashMap<usize, u32> {
    let mut dist = HashMap::from([(start, 0)]);
    let mut queue = std::collections::VecDeque::from([start]);
    while let Some(cell) = queue.pop_front() {
        for d in 0..4 {
            let next = region.step(cell, d);
            if !dist.contains_key(&next) {
                dist.insert(next, dist[&cell] + 1);
                queue.push_back(next);
            }
        }
    }
    dist
}

/// The first straightforward version of part one, kept as the test oracle: a grid BFS from every
/// robot, its nearest shelter, summed.
pub fn part_one_naive(input: &str) -> Option<u64> {
    product(input, |region| {
        let mut total = 0u64;
        for robot in naive_robots(region)? {
            let dist = naive_distances(region, robot);
            let nearest = dist
                .iter()
                .filter(|&(&cell, _)| region.cells[cell] == SHELTER)
                .map(|(_, &d)| d)
                .min()?;
            total = total.checked_add(u64::from(nearest))?;
        }
        Some(total)
    })
}

/// The first straightforward version of part two, kept as the test oracle: a breadth-first
/// search over the joint grid positions, one broadcast moving every robot that can, each state a
/// `Vec` in a `HashSet`. Exponential: run it on small inputs only.
pub fn part_two_naive(input: &str) -> Option<u64> {
    product(input, |region| {
        let robots = naive_robots(region)?;
        let done = |pos: &[usize]| pos.iter().all(|&p| region.cells[p] == SHELTER);
        let mut seen = HashSet::from([robots.clone()]);
        let mut layer = vec![robots];
        let mut steps = 0;
        while !layer.is_empty() {
            let mut next_layer = Vec::new();
            for pos in layer {
                if done(&pos) {
                    return Some(steps);
                }
                for d in 0..4 {
                    let moved: Vec<usize> = pos.iter().map(|&p| region.step(p, d)).collect();
                    if seen.insert(moved.clone()) {
                        next_layer.push(moved);
                    }
                }
            }
            layer = next_layer;
            steps += 1;
        }
        None
    })
}

/// The fastest Rust version ("best per language" benchmark), restored from commit `90e72ff`;
/// see `docs/day10.md`.
pub mod best {
    use advent_of_code::fx::FxHashMap;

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

    /// The cheapest assignment of robots to distinct shelters, ignoring that robots block each
    /// other, split by maze component: robots in different components never compete for a
    /// shelter, so each component gets its own (tiny) DP. One distance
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

    pub fn part_one_best(input: &str) -> Option<u64> {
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

    /// Product over the regions of `solve(robots)`.
    fn solve_two(input: &str, solve: impl Fn(&[Robot]) -> Option<u64>) -> Option<u64> {
        parse(input)
            .iter()
            .map(|region| solve(&robots(region)))
            .product()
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

    /// Fewest broadcast instructions for one region (A* over the distinct robots).
    pub fn broadcast(robots: &[Robot]) -> Option<u64> {
        broadcast_astar(&distinct(robots))
    }

    pub fn part_two_best(input: &str) -> Option<u64> {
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

        /// At most one robot per maze, the input shape both variants accept: they must agree
        /// with today's naive twins.
        #[test]
        fn test_best_matches_naive_on_random_mazes() {
            use super::super::{part_one_naive, part_two_naive};
            let mut rng = XorShift(0x1010_2026_0000_0002);
            let (mut solvable, mut unsolvable) = (0, 0);
            for _ in 0..200 {
                let input = random_input(&mut rng, |_| 1);
                assert_eq!(part_one_best(&input), part_one_naive(&input), "{input}");
                // Broadcasting can be impossible (two mazes that never line up), so `None`
                // is a valid answer here; the versions only have to agree.
                let expected = part_two_naive(&input);
                assert_eq!(part_two_best(&input), expected, "{input}");
                if expected.is_some() {
                    solvable += 1;
                } else {
                    unsolvable += 1;
                }
            }
            assert!(
                solvable > 20 && unsolvable > 20,
                "{solvable} / {unsolvable}"
            );
        }

        /// Several robots per maze: the assignment DP must match a brute force over every
        /// injective choice of shelters (robots ignore each other in this model).
        #[test]
        fn test_part_one_assignment_matches_brute_force() {
            fn brute(cost: &[Vec<u32>], taken: &mut Vec<bool>) -> Option<u64> {
                let Some((row, rest)) = cost.split_first() else {
                    return Some(0);
                };
                let mut best = None;
                for (s, &c) in row.iter().enumerate() {
                    if c != u32::MAX && !taken[s] {
                        taken[s] = true;
                        if let Some(more) = brute(rest, taken) {
                            let total = more + u64::from(c);
                            best = Some(best.map_or(total, |b: u64| b.min(total)));
                        }
                        taken[s] = false;
                    }
                }
                best
            }
            let mut rng = XorShift(0x1010_2026_0000_0001);
            for _ in 0..300 {
                let input = random_input(&mut rng, |rng| 1 + rng.below(3));
                let expected: Option<u64> = parse(&input)
                    .iter()
                    .map(|region| {
                        let cost: Vec<Vec<u32>> = region
                            .robots
                            .iter()
                            .map(|&r| {
                                let mut dist = vec![u32::MAX; region.cells.len()];
                                bfs(region, r, &mut dist, &mut Vec::new());
                                region.shelters.iter().map(|&s| dist[s]).collect()
                            })
                            .collect();
                        brute(&cost, &mut vec![false; region.shelters.len()])
                    })
                    .product();
                assert_eq!(part_one_best(&input), expected, "{input}");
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
            assert_eq!(part_two_best(&input), super::super::part_two_naive(&input));
            // Part one adds the three identical walks.
            let single = part_one_best(&input).unwrap();
            assert_eq!(single % 3, 0);
        }

        #[test]
        fn test_crlf_and_robotless_regions() {
            let example = read_file("examples", super::super::DAY);
            let crlf = example.replace('\n', "\r\n");
            assert_eq!(part_one_best(&crlf), Some(48384));
            // A region without robots needs 0 instructions, so the product is 0.
            let extra = format!("{example}\n#####\n#S..#\n#####\n");
            assert_eq!(part_one_best(&extra), Some(0));
            assert_eq!(part_two_best(&extra), Some(0));
        }

        #[test]
        #[should_panic(expected = "not walled in")]
        fn test_open_border_panics() {
            part_one_best("#.#\n#@#\n#S#\n");
        }

        #[test]
        #[should_panic(expected = "rows of different lengths")]
        fn test_ragged_region_panics() {
            part_one_best("####\n#@S#\n###\n");
        }

        #[test]
        #[should_panic(expected = "two robots share a maze component")]
        fn test_shared_component_is_not_supported_in_part_two() {
            // Two robots in one maze could block each other: part two refuses.
            part_two_best("#####\n#@.@#\n#S#S#\n#####\n");
        }

        #[test]
        fn test_part_one_ignores_collisions_in_a_shared_component() {
            // Part one's model: assignment by distances (each robot walks to its own shelter).
            assert_eq!(part_one_best("#####\n#@.@#\n#S#S#\n#####\n"), Some(2));
        }

        #[test]
        fn test_several_shelters_and_none() {
            // One robot, two shelters in its maze: the nearer one counts.
            let two = "########\n#S.@..S#\n########\n";
            assert_eq!(part_one_best(two), Some(2));
            assert_eq!(part_two_best(two), Some(2));
            // A robot without a shelter has no solution.
            let none = "#####\n#@..#\n#####\n";
            assert_eq!(part_one_best(none), None);
            assert_eq!(part_two_best(none), None);
        }

        #[test]
        fn test_part_one() {
            let regions = parse(&read_file("examples", super::super::DAY));
            let each: Vec<_> = regions.iter().map(min_assignment_split).collect();
            assert_eq!(each, vec![Some(28), Some(36), Some(48)]);
            assert_eq!(
                part_one_best(&read_file("examples", super::super::DAY)),
                Some(48384)
            );
        }

        #[test]
        fn test_part_two() {
            let regions = parse(&read_file("examples", super::super::DAY));
            let each: Vec<_> = regions.iter().map(|r| broadcast(&robots(r))).collect();
            assert_eq!(each, vec![Some(21), Some(16), Some(34)]);
            assert_eq!(
                part_two_best(&read_file("examples", super::super::DAY)),
                Some(21 * 16 * 34)
            );
        }
    }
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

    /// Puts at most one robot and 1–2 shelters on distinct random path cells of a maze.
    fn populate(rng: &mut XorShift, grid: &mut [Vec<u8>]) {
        let mut cells: Vec<(usize, usize)> = (0..grid.len())
            .flat_map(|r| (0..grid[0].len()).map(move |c| (r, c)))
            .filter(|&(r, c)| grid[r][c] == b'.')
            .collect();
        rng.shuffle(&mut cells);
        let marks = *b"@SS";
        let count = (1 + rng.below(3)).min(cells.len());
        for (&(r, c), &mark) in cells.iter().zip(&marks).take(count) {
            grid[r][c] = mark;
        }
    }

    /// Mazes of the same height side by side (sharing the wall column) as one region.
    fn region_text(mazes: &[Vec<Vec<u8>>]) -> String {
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

    /// Random inputs of 1–3 regions, each of 1–4 mazes with at most one robot per maze.
    fn random_input(rng: &mut XorShift) -> String {
        let regions: Vec<String> = (0..1 + rng.below(3))
            .map(|_| {
                let h = 1 + rng.below(4);
                let mazes: Vec<_> = (0..1 + rng.below(4))
                    .map(|_| {
                        let w = 1 + rng.below(4);
                        let mut m = maze(rng, h, w);
                        populate(rng, &mut m);
                        m
                    })
                    .collect();
                region_text(&mazes)
            })
            .collect();
        regions.join("\n")
    }

    #[test]
    fn test_part_one() {
        let input = read_file("examples", DAY);
        let regions = parse(&input).unwrap();
        let each: Vec<_> = regions.iter().map(single_moves).collect();
        assert_eq!(each, vec![Some(28), Some(36), Some(48)]);
        assert_eq!(part_one(&input), Some(48384));
        assert_eq!(part_one_naive(&input), Some(48384));
    }

    #[test]
    fn test_part_two() {
        let input = read_file("examples", DAY);
        let regions = parse(&input).unwrap();
        let each: Vec<_> = regions.iter().map(broadcast_moves).collect();
        assert_eq!(each, vec![Some(21), Some(16), Some(34)]);
        assert_eq!(part_two(&input), Some(21 * 16 * 34));
        assert_eq!(part_two_naive(&input), Some(21 * 16 * 34));
    }

    #[test]
    fn test_reference_matches_naive_on_random_mazes() {
        let mut rng = XorShift(0x1010_2026_0000_0002);
        let (mut solvable, mut unsolvable) = (0, 0);
        for _ in 0..300 {
            let input = random_input(&mut rng);
            assert_eq!(part_one(&input), part_one_naive(&input), "{input}");
            // Broadcasting can be impossible (two mazes that never line up), so `None` is a
            // valid answer here; the versions only have to agree.
            let expected = part_two_naive(&input);
            assert_eq!(part_two(&input), expected, "{input}");
            if expected.is_some() {
                solvable += 1;
            } else {
                unsolvable += 1;
            }
        }
        assert!(
            solvable > 30 && unsolvable > 30,
            "{solvable} / {unsolvable}"
        );
    }

    #[test]
    fn test_shared_compartment_is_unsupported() {
        // Two robots in one compartment could block each other: neither part models that.
        let shared = "#####\n#@.@#\n#S#S#\n#####\n";
        for solve in [part_one, part_one_naive, part_two, part_two_naive] {
            assert_eq!(solve(shared), None);
        }
    }

    #[test]
    fn test_several_shelters_and_none() {
        // One robot, two shelters in its maze: the nearer one counts.
        let two = "########\n#S.@..S#\n########\n";
        for solve in [part_one, part_one_naive, part_two, part_two_naive] {
            assert_eq!(solve(two), Some(2));
        }
        // A robot without a shelter has no solution.
        let none = "#####\n#@..#\n#####\n";
        for solve in [part_one, part_one_naive, part_two, part_two_naive] {
            assert_eq!(solve(none), None);
        }
    }

    #[test]
    fn test_crlf_robotless_and_ragged_regions() {
        let example = read_file("examples", DAY);
        let crlf = example.replace('\n', "\r\n");
        assert_eq!(part_one(&crlf), Some(48384));
        // A region without robots needs 0 instructions, so the product is 0.
        let extra = format!("{example}\n#####\n#S..#\n#####\n");
        for solve in [part_one, part_one_naive, part_two, part_two_naive] {
            assert_eq!(solve(&extra), Some(0));
        }
        // The outside of the diagram and the missing end of a short row are walls.
        for solve in [part_one, part_one_naive, part_two, part_two_naive] {
            assert_eq!(solve(".@.S\n.."), Some(2));
        }
    }

    #[test]
    fn test_malformed_input() {
        for bad in ["", "\n\n", "#@x#\n#S.#\n"] {
            for solve in [part_one, part_one_naive, part_two, part_two_naive] {
                assert_eq!(solve(bad), None, "{bad:?}");
            }
        }
    }
}
