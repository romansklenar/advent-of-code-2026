advent_of_code::solution!(10);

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

pub fn part_two(input: &str) -> Option<u64> {
    let _ = input;
    None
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
        assert_eq!(part_two(&read_file("examples", DAY)), None);
    }
}
