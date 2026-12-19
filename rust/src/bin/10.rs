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
