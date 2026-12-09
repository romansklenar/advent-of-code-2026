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

const UNKNOWN: u8 = 0;
const ON: u8 = 1;
const OFF: u8 = 2;

/// Search state for part two: every edge between two neighbouring cells is
/// unknown, on (the loop uses it) or off. Edge ids: `r * cols + c` joins (r, c) and
/// (r, c + 1); `rows * cols + r * cols + c` joins (r, c) and (r + 1, c).
#[derive(Clone)]
pub struct Loop {
    rows: usize,
    cols: usize,
    blocked: Vec<bool>,
    cells: usize,
    edges: Vec<u8>,
    /// For a cell at the end of a path of on edges (or an isolated cell): the other end.
    end: Vec<usize>,
    on_count: usize,
    queue: Vec<usize>,
}

impl Loop {
    pub fn new(input: &str) -> Option<Self> {
        let grid = parse(input);
        let rows = grid.len();
        let cols = grid[0].len();
        let blocked: Vec<bool> = grid.iter().flatten().map(|d| d.is_none()).collect();
        let mut state = Loop {
            rows,
            cols,
            cells: blocked.iter().filter(|&&b| !b).count(),
            blocked,
            edges: vec![UNKNOWN; 2 * rows * cols],
            end: (0..rows * cols).collect(),
            on_count: 0,
            queue: Vec::new(),
        };
        for r in 0..rows {
            for c in 0..cols {
                let id = r * cols + c;
                for dir in [UP, DOWN, LEFT, RIGHT] {
                    if let Some((e, _)) = state.edge(id, dir) {
                        if state.blocked[id] || state.blocked[state.other(e, id)] {
                            state.set(e, OFF)?;
                        }
                    }
                }
                if let Some(d) = grid[r][c]
                    && d.count_ones() == 1
                {
                    let conn = SHAPES[d.trailing_zeros() as usize].1;
                    for dir in [UP, DOWN, LEFT, RIGHT] {
                        match state.edge(id, dir) {
                            Some((e, _)) => state.set(e, if conn & dir != 0 { ON } else { OFF })?,
                            None if conn & dir != 0 => return None,
                            None => {}
                        }
                    }
                }
            }
        }
        state.queue.extend(0..rows * cols);
        state.propagate()?;
        Some(state)
    }

    /// The edge leaving cell `id` towards `dir` and the neighbouring cell.
    fn edge(&self, id: usize, dir: u8) -> Option<(usize, usize)> {
        let (r, c, n) = (id / self.cols, id % self.cols, self.rows * self.cols);
        match dir {
            UP if r > 0 => Some((n + id - self.cols, id - self.cols)),
            DOWN if r + 1 < self.rows => Some((n + id, id + self.cols)),
            LEFT if c > 0 => Some((id - 1, id - 1)),
            RIGHT if c + 1 < self.cols => Some((id, id + 1)),
            _ => None,
        }
    }

    fn other(&self, e: usize, id: usize) -> usize {
        let n = self.rows * self.cols;
        let (a, b) = if e < n {
            (e, e + 1)
        } else {
            (e - n, e - n + self.cols)
        };
        if a == id { b } else { a }
    }

    /// The edge joining two adjacent cells, if they are adjacent.
    fn between(&self, a: usize, b: usize) -> Option<usize> {
        [UP, DOWN, LEFT, RIGHT]
            .into_iter()
            .filter_map(|d| self.edge(a, d))
            .find(|&(_, n)| n == b)
            .map(|(e, _)| e)
    }

    /// Sets an edge; `None` on a contradiction.
    fn set(&mut self, e: usize, value: u8) -> Option<()> {
        if self.edges[e] == value {
            return Some(());
        }
        if self.edges[e] != UNKNOWN {
            return None;
        }
        self.edges[e] = value;
        let n = self.rows * self.cols;
        let (u, v) = if e < n {
            (e, e + 1)
        } else {
            (e - n, e - n + self.cols)
        };
        self.queue.push(u);
        self.queue.push(v);
        if value == ON {
            self.on_count += 1;
            let (a, b) = (self.end[u], self.end[v]);
            if a == v {
                // Closing a loop: only allowed when it is the loop through every cell.
                return (self.on_count == self.cells).then_some(());
            }
            self.end[a] = b;
            self.end[b] = a;
            // Joining the two new ends would close a smaller loop.
            if self.on_count + 1 < self.cells
                && let Some(e2) = self.between(a, b)
                && self.edges[e2] == UNKNOWN
            {
                self.set(e2, OFF)?;
            }
        }
        Some(())
    }

    /// Degree rule: every free cell has exactly two on edges.
    fn propagate(&mut self) -> Option<()> {
        while let Some(id) = self.queue.pop() {
            if self.blocked[id] {
                continue;
            }
            let mut on = 0;
            let mut unknown = [0; 4];
            let mut n_unknown = 0;
            for dir in [UP, DOWN, LEFT, RIGHT] {
                if let Some((e, _)) = self.edge(id, dir) {
                    match self.edges[e] {
                        ON => on += 1,
                        UNKNOWN => {
                            unknown[n_unknown] = e;
                            n_unknown += 1;
                        }
                        _ => {}
                    }
                }
            }
            if on > 2 || on + n_unknown < 2 {
                return None;
            }
            if n_unknown > 0 && (on == 2 || on + n_unknown == 2) {
                let value = if on == 2 { OFF } else { ON };
                for &e in &unknown[..n_unknown] {
                    self.set(e, value)?;
                }
            }
        }
        Some(())
    }

    /// Depth-first search; pushes up to `limit` solutions into `found`.
    pub fn solve(self, found: &mut Vec<Loop>, limit: usize) {
        // Branch on an unknown edge of a path end (fewest choices), else any unknown edge.
        let mut pick = None;
        for id in 0..self.rows * self.cols {
            if self.blocked[id] {
                continue;
            }
            let mut on = 0;
            let mut first = None;
            for dir in [UP, DOWN, LEFT, RIGHT] {
                if let Some((e, _)) = self.edge(id, dir) {
                    match self.edges[e] {
                        ON => on += 1,
                        UNKNOWN => first = first.or(Some(e)),
                        _ => {}
                    }
                }
            }
            if let Some(e) = first {
                pick = Some(e);
                if on == 1 {
                    break;
                }
            }
        }
        let Some(e) = pick else {
            if self.on_count == self.cells {
                found.push(self);
            }
            return;
        };
        for value in [ON, OFF] {
            if found.len() >= limit {
                return;
            }
            let mut next = self.clone();
            if next.set(e, value).is_some() && next.propagate().is_some() {
                next.solve(found, limit);
            }
        }
    }

    /// The loop drawn with the tile characters (`#` for obstructions).
    pub fn render(&self) -> String {
        let mut out = String::new();
        for id in 0..self.rows * self.cols {
            let conn = [UP, DOWN, LEFT, RIGHT]
                .into_iter()
                .filter(|&d| self.edge(id, d).is_some_and(|(e, _)| self.edges[e] == ON))
                .fold(0, |m, d| m | d);
            out.push(
                SHAPES
                    .iter()
                    .find(|s| s.1 == conn)
                    .map_or('#', |s| s.0 as char),
            );
            if id % self.cols + 1 == self.cols {
                out.push('\n');
            }
        }
        out
    }

    /// Print time of the whole loop.
    pub fn print_time(&self) -> u64 {
        let mut total = 0;
        for id in 0..self.rows * self.cols {
            let conn = [UP, DOWN, LEFT, RIGHT]
                .into_iter()
                .filter(|&d| self.edge(id, d).is_some_and(|(e, _)| self.edges[e] == ON))
                .fold(0, |m, d| m | d);
            if let Some(shape) = SHAPES.iter().find(|s| s.1 == conn) {
                total += shape.2 * (1 + (id / self.cols) as u64 + 1000 * (id % self.cols) as u64);
            }
        }
        total
    }
}

/// All loops (up to `limit`) through every free cell that keep the given traces.
pub fn solutions(input: &str, limit: usize) -> Vec<Loop> {
    let mut found = Vec::new();
    if let Some(state) = Loop::new(input) {
        state.solve(&mut found, limit);
    }
    found
}

pub fn part_two(input: &str) -> Option<u64> {
    let found = solutions(input, 1);
    found.first().map(Loop::print_time)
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
        assert_eq!(part_two(&read_file("examples", DAY)), Some(662985));
        assert_eq!(part_two(&read_file_part("examples", DAY, 2)), Some(50104));
        assert_eq!(part_two(&read_file_part("examples", DAY, 3)), Some(2663193));
    }

    #[test]
    fn test_part_two_examples_have_unique_loop() {
        for part in [1, 2, 3] {
            let input = if part == 1 {
                read_file("examples", DAY)
            } else {
                read_file_part("examples", DAY, part)
            };
            assert_eq!(solutions(&input, 2).len(), 1, "example {part}");
        }
    }
}
