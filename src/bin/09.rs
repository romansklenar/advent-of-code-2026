advent_of_code::solution!(9);

// Directions a trace can connect to.
const UP: u8 = 1;
const DOWN: u8 = 2;
const LEFT: u8 = 4;
const RIGHT: u8 = 8;

/// The six trace shapes: tile character, connections, base print time.
const SHAPES: [(u8, u8, u64); 6] = [
    (b'|', UP | DOWN, 2),
    (b'-', LEFT | RIGHT, 3),
    (b'F', DOWN | RIGHT, 5),
    (b'7', DOWN | LEFT, 7),
    (b'L', UP | RIGHT, 11),
    (b'J', UP | LEFT, 13),
];
const ALL: u8 = 0b11_1111;

/// Parsed board: `domains[r][c]` is a bitmask of the shapes still possible
/// (bit i = `SHAPES[i]`), `None` for an obstruction.
pub fn parse(input: &str) -> Vec<Vec<Option<u8>>> {
    input
        .lines()
        .filter(|l| !l.is_empty())
        .map(|line| {
            line.bytes()
                .map(|b| match b {
                    b'#' => None,
                    b'.' => Some(ALL),
                    _ => Some(1 << SHAPES.iter().position(|s| s.0 == b).expect("unknown tile")),
                })
                .collect()
        })
        .collect()
}

/// Shapes whose connection toward `dir` equals `connects`.
fn shapes_with(dir: u8, connects: bool) -> u8 {
    (0..6)
        .filter(|&i| (SHAPES[i].1 & dir != 0) == connects)
        .fold(0, |m, i| m | 1 << i)
}

/// Straightforward arc consistency: sweep the whole board, removing every shape
/// that no shape of some neighbour agrees with, until nothing changes.
pub fn deduce_naive(grid: &mut [Vec<Option<u8>>]) {
    let rows = grid.len() as isize;
    let cols = grid[0].len() as isize;
    let dirs = [
        (UP, DOWN, -1, 0),
        (DOWN, UP, 1, 0),
        (LEFT, RIGHT, 0, -1),
        (RIGHT, LEFT, 0, 1),
    ];
    loop {
        let mut changed = false;
        for r in 0..rows {
            for c in 0..cols {
                let Some(mut dom) = grid[r as usize][c as usize] else {
                    continue;
                };
                for &(dir, back, dr, dc) in &dirs {
                    let (nr, nc) = (r + dr, c + dc);
                    let neighbour = if nr < 0 || nc < 0 || nr >= rows || nc >= cols {
                        None
                    } else {
                        grid[nr as usize][nc as usize]
                    };
                    // Which answers to "does the neighbour connect back?" are still possible.
                    let (can_yes, can_no) = match neighbour {
                        None => (false, true),
                        Some(n) => (
                            n & shapes_with(back, true) != 0,
                            n & shapes_with(back, false) != 0,
                        ),
                    };
                    let mut allowed = 0;
                    if can_yes {
                        allowed |= shapes_with(dir, true);
                    }
                    if can_no {
                        allowed |= shapes_with(dir, false);
                    }
                    dom &= allowed;
                }
                if Some(dom) != grid[r as usize][c as usize] {
                    grid[r as usize][c as usize] = Some(dom);
                    changed = true;
                }
            }
        }
        if !changed {
            break;
        }
    }
}

/// Sum of base print time × position factor over tiles with exactly one possible shape.
pub fn print_time(grid: &[Vec<Option<u8>>]) -> u64 {
    let mut total = 0;
    for (r, row) in grid.iter().enumerate() {
        for (c, dom) in row.iter().enumerate() {
            if let Some(d) = dom
                && d.count_ones() == 1
            {
                total += SHAPES[d.trailing_zeros() as usize].2 * (1 + r as u64 + 1000 * c as u64);
            }
        }
    }
    total
}

pub fn part_one(input: &str) -> Option<u64> {
    let mut grid = parse(input);
    deduce_naive(&mut grid);
    Some(print_time(&grid))
}

pub fn part_two(input: &str) -> Option<u64> {
    let _ = input;
    None
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::template::{read_file, read_file_part};

    #[test]
    fn test_part_one() {
        assert_eq!(part_one(&read_file("examples", DAY)), Some(290521));
        assert_eq!(part_one(&read_file_part("examples", DAY, 2)), Some(50104));
        assert_eq!(part_one(&read_file_part("examples", DAY, 3)), Some(1853455));
    }

    #[test]
    fn test_part_two() {
        let result = part_two(&read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
