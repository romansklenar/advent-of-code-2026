advent_of_code::solution!(10);

use advent_of_code::fx::{FxHashMap, FxHashSet};
use std::collections::VecDeque;

/// One region: the grid rows, robot and shelter positions as flat indices.
pub struct Region {
    pub width: usize,
    pub cells: Vec<u8>,
    pub robots: Vec<usize>,
    pub shelters: Vec<usize>,
}

pub fn parse(input: &str) -> Vec<Region> {
    input
        .split("\n\n")
        .filter(|block| !block.trim().is_empty())
        .map(|block| {
            let rows: Vec<&[u8]> = block
                .lines()
                .filter(|l| !l.is_empty())
                .map(str::as_bytes)
                .collect();
            let width = rows[0].len();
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
        })
        .collect()
}

/// BFS distances from `start` to every cell (`u32::MAX` = unreachable).
pub fn distances(region: &Region, start: usize) -> Vec<u32> {
    let mut dist = vec![u32::MAX; region.cells.len()];
    let mut queue = VecDeque::from([start]);
    dist[start] = 0;
    while let Some(cell) = queue.pop_front() {
        for next in [cell - region.width, cell + region.width, cell - 1, cell + 1] {
            if region.cells[next] != b'#' && dist[next] == u32::MAX {
                dist[next] = dist[cell] + 1;
                queue.push_back(next);
            }
        }
    }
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
    let n = region.shelters.len();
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
    let full = (0..1usize << n).filter(|m| m.count_ones() as usize == cost.len());
    full.map(|m| best[m]).min().filter(|&b| b != u64::MAX)
}

pub fn part_one(input: &str) -> Option<u64> {
    parse(input).iter().map(min_assignment).product()
}

/// Part two's per-robot model: the cells a robot can reach (its own maze component),
/// numbered locally, with the move table `step[cell * 4 + dir]` and the shelter's local index.
pub struct Robot {
    pub step: Vec<u16>,
    pub shelter: u16,
    pub bits: u32,
}

/// Builds one `Robot` per robot; `None` if a robot's component does not hold exactly one
/// robot and one shelter (then robots could meet, which this model does not handle).
pub fn robots(region: &Region) -> Option<Vec<Robot>> {
    region
        .robots
        .iter()
        .map(|&start| {
            let dist = distances(region, start);
            let cells: Vec<usize> = (0..region.cells.len())
                .filter(|&i| dist[i] != u32::MAX)
                .collect();
            let mut local = vec![u16::MAX; region.cells.len()];
            for (i, &c) in cells.iter().enumerate() {
                local[c] = i as u16;
            }
            let robots = cells.iter().filter(|&&c| region.cells[c] == b'@').count();
            let shelters: Vec<usize> = cells
                .iter()
                .copied()
                .filter(|&c| region.cells[c] == b'S')
                .collect();
            if robots != 1 || shelters.len() != 1 {
                return None;
            }
            // Local index 0 is the start (BFS order), so the start state is all zeros.
            let mut step = Vec::with_capacity(cells.len() * 4);
            for &c in &cells {
                for next in [c - region.width, c + region.width, c - 1, c + 1] {
                    step.push(if region.cells[next] == b'#' {
                        local[c]
                    } else {
                        local[next]
                    });
                }
            }
            let bits = usize::BITS - (cells.len() - 1).leading_zeros();
            Some(Robot {
                step,
                shelter: local[shelters[0]],
                bits: bits.max(1),
            })
        })
        .collect()
}

/// Breadth-first search over the joint positions (packed into a `u128`): the fewest
/// broadcast instructions that put every robot on its shelter.
pub fn broadcast_naive(robots: &[Robot]) -> Option<u64> {
    let offsets: Vec<u32> = robots
        .iter()
        .scan(0, |acc, r| {
            let o = *acc;
            *acc += r.bits;
            Some(o)
        })
        .collect();
    assert!(
        offsets.last().unwrap() + robots.last().unwrap().bits <= 128,
        "state too large"
    );
    let target: u128 = robots
        .iter()
        .zip(&offsets)
        .map(|(r, &o)| (r.shelter as u128) << o)
        .sum();
    let mut seen = FxHashSet::default();
    let mut frontier = vec![0u128];
    seen.insert(0u128);
    for depth in 0.. {
        if frontier.is_empty() {
            return None;
        }
        if frontier.contains(&target) {
            return Some(depth);
        }
        let mut next = Vec::new();
        for &state in &frontier {
            for dir in 0..4 {
                let mut moved = 0u128;
                for (r, &o) in robots.iter().zip(&offsets) {
                    let pos = (state >> o) as usize & ((1 << r.bits) - 1);
                    moved |= (r.step[pos * 4 + dir] as u128) << o;
                }
                if seen.insert(moved) {
                    next.push(moved);
                }
            }
        }
        frontier = next;
    }
    unreachable!()
}

pub fn part_two_naive(input: &str) -> Option<u64> {
    parse(input)
        .iter()
        .map(|region| broadcast_naive(&robots(region)?))
        .product()
}

/// Distance from every local cell to the robot's shelter along the move graph
/// (reverse BFS: a move is a function cell -> cell, so walk it backwards).
pub fn to_shelter(robot: &Robot) -> Vec<u32> {
    let n = robot.step.len() / 4;
    let mut reverse = vec![Vec::new(); n];
    for (i, &to) in robot.step.iter().enumerate() {
        reverse[to as usize].push(i / 4);
    }
    let mut dist = vec![u32::MAX; n];
    dist[robot.shelter as usize] = 0;
    let mut queue = VecDeque::from([robot.shelter as usize]);
    while let Some(cell) = queue.pop_front() {
        for &from in &reverse[cell] {
            if dist[from] == u32::MAX {
                dist[from] = dist[cell] + 1;
                queue.push_back(from);
            }
        }
    }
    dist
}

/// IDA*: depth-first search with an increasing length limit. The lower bound is the
/// largest remaining distance of any robot (one instruction moves each robot at most one
/// step). `failed[state]` remembers the largest budget a state is known to fail with.
/// Robots with an identical maze (same move table and shelter) move identically, so only
/// one of each kind is tracked.
pub fn broadcast(robots: &[Robot]) -> Option<u64> {
    let mut kinds: Vec<&Robot> = Vec::new();
    for robot in robots {
        if !kinds
            .iter()
            .any(|k| k.step == robot.step && k.shelter == robot.shelter)
        {
            kinds.push(robot);
        }
    }
    let search = Search {
        dist: kinds.iter().map(|r| to_shelter(r)).collect(),
        step: kinds.iter().map(|r| r.step.as_slice()).collect(),
    };
    let start = vec![0u16; kinds.len()];
    let mut limit = search.bound(&start);
    if limit == u32::MAX {
        return None;
    }
    let mut failed = FxHashMap::default();
    let mut state = start;
    while !search.dfs(&mut state, limit, &mut failed) {
        limit += 1;
    }
    Some(limit as u64)
}

struct Search<'a> {
    dist: Vec<Vec<u32>>,
    step: Vec<&'a [u16]>,
}

impl Search<'_> {
    fn bound(&self, state: &[u16]) -> u32 {
        state
            .iter()
            .zip(&self.dist)
            .map(|(&p, d)| d[p as usize])
            .max()
            .unwrap_or(0)
    }

    /// Can every robot reach its shelter within `budget` more instructions?
    fn dfs(
        &self,
        state: &mut Vec<u16>,
        budget: u32,
        failed: &mut FxHashMap<Vec<u16>, u32>,
    ) -> bool {
        let bound = self.bound(state);
        if bound == 0 {
            return true;
        }
        if bound > budget || failed.get(state.as_slice()).is_some_and(|&b| b >= budget) {
            return false;
        }
        let saved = state.clone();
        for dir in 0..4 {
            for (p, step) in state.iter_mut().zip(&self.step) {
                *p = step[*p as usize * 4 + dir];
            }
            if *state != saved && self.dfs(state, budget - 1, failed) {
                return true;
            }
            state.copy_from_slice(&saved);
        }
        failed.insert(saved, budget);
        false
    }
}

pub fn part_two(input: &str) -> Option<u64> {
    parse(input)
        .iter()
        .map(|region| broadcast(&robots(region)?))
        .product()
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::template::read_file;

    #[test]
    fn test_part_one() {
        let regions = parse(&read_file("examples", DAY));
        let each: Vec<_> = regions.iter().map(min_assignment).collect();
        assert_eq!(each, vec![Some(28), Some(36), Some(48)]);
        assert_eq!(part_one(&read_file("examples", DAY)), Some(48384));
    }

    #[test]
    fn test_part_two() {
        let regions = parse(&read_file("examples", DAY));
        let each: Vec<_> = regions
            .iter()
            .map(|r| broadcast_naive(&robots(r).unwrap()))
            .collect();
        assert_eq!(each, vec![Some(21), Some(16), Some(34)]);
        let fast: Vec<_> = regions
            .iter()
            .map(|r| broadcast(&robots(r).unwrap()))
            .collect();
        assert_eq!(fast, each);
        assert_eq!(part_two(&read_file("examples", DAY)), Some(21 * 16 * 34));
        assert_eq!(
            part_two_naive(&read_file("examples", DAY)),
            Some(21 * 16 * 34)
        );
    }
}
