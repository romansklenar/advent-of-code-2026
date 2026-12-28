//! Day 9: Peaceful Parlor. Algorithm and measurements: `docs/day09.md`.
//!
//! Both parts deduce connections on the edges between neighbouring tiles; no `best` module, the
//! reference is also the fastest version.
advent_of_code::solution!(9);

// Directions a trace can connect to, in the order `Board::edges_of` uses.
const UP: u8 = 1;
const DOWN: u8 = 2;
const LEFT: u8 = 4;
const RIGHT: u8 = 8;
const DIRS: [u8; 4] = [UP, DOWN, LEFT, RIGHT];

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

/// Base print time indexed by a cell's connection mask (0 = not a single trace).
const COST_BY_CONN: [u64; 16] = {
    let mut table = [0; 16];
    let mut i = 0;
    while i < SHAPES.len() {
        table[SHAPES[i].1 as usize] = SHAPES[i].2;
        i += 1;
    }
    table
};

/// Position factor of the tile in row `r`, column `c` (both from 0).
fn weight(r: usize, c: usize) -> u64 {
    1 + r as u64 + 1000 * c as u64
}

/// The board's rows. Malformed input (empty, rows of different lengths) panics, like an
/// unknown tile does, so `None` from the solvers means only "no solution" (contradictory
/// traces, or in part two no unique loop).
fn rows(input: &str) -> Vec<&[u8]> {
    let rows: Vec<&[u8]> = input
        .lines()
        .map(str::as_bytes)
        .filter(|l| !l.is_empty())
        .collect();
    let width = rows.first().expect("empty board").len();
    assert!(
        rows.iter().all(|row| row.len() == width),
        "rows of different lengths"
    );
    rows
}

/// Index into `SHAPES` of a trace character.
fn shape_index(b: u8) -> usize {
    SHAPES
        .iter()
        .position(|s| s.0 == b)
        .unwrap_or_else(|| panic!("unknown tile {:?}", b as char))
}

/// Parsed board: `grid[r][c]` is a bitmask of the shapes still possible
/// (bit i = `SHAPES[i]`), `None` for an obstruction.
pub fn parse(input: &str) -> Vec<Vec<Option<u8>>> {
    rows(input)
        .iter()
        .map(|row| {
            row.iter()
                .map(|&b| match b {
                    b'#' => None,
                    b'.' => Some(ALL),
                    _ => Some(1 << shape_index(b)),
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
/// `None` when a tile runs out of shapes (the traces contradict each other).
pub fn deduce_naive(grid: &mut [Vec<Option<u8>>]) -> Option<()> {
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
                    // Off the board counts as an obstruction.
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
                if dom == 0 {
                    return None;
                }
                if Some(dom) != grid[r as usize][c as usize] {
                    grid[r as usize][c as usize] = Some(dom);
                    changed = true;
                }
            }
        }
        if !changed {
            return Some(());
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
                total += SHAPES[d.trailing_zeros() as usize].2 * weight(r, c);
            }
        }
    }
    total
}

pub fn part_one_naive(input: &str) -> Option<u64> {
    let mut grid = parse(input);
    deduce_naive(&mut grid)?;
    Some(print_time(&grid))
}

/// Same deduction on edges: a cell's possible shapes are always "two directions out of
/// those not ruled out, including those forced", so arc consistency on shapes is exactly
/// the degree-two rule on edges.
pub fn part_one(input: &str) -> Option<u64> {
    Some(Board::new(input, false)?.print_time())
}

const UNKNOWN: u8 = 0;
const ON: u8 = 1;
const OFF: u8 = 2;

/// Search state of the naive part two: every edge between two neighbouring cells is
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
        for (id, &domain) in grid.iter().flatten().enumerate() {
            // Every edge that touches an obstruction is set OFF from the obstruction's side.
            if domain.is_none() {
                let edges: Vec<usize> = state.cell_edges(id).collect();
                for e in edges {
                    state.set(e, OFF)?;
                }
            }
            if let Some(d) = domain
                && d.count_ones() == 1
            {
                let conn = SHAPES[d.trailing_zeros() as usize].1;
                for dir in DIRS {
                    match state.edge(id, dir) {
                        Some((e, _)) => state.set(e, if conn & dir != 0 { ON } else { OFF })?,
                        None if conn & dir != 0 => return None,
                        None => {}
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

    /// The edges of a cell that stay on the board.
    fn cell_edges(&self, id: usize) -> impl Iterator<Item = usize> + use<'_> {
        DIRS.into_iter()
            .filter_map(move |d| self.edge(id, d).map(|(e, _)| e))
    }

    /// The two cells an edge joins.
    fn ends(&self, e: usize) -> (usize, usize) {
        let n = self.rows * self.cols;
        if e < n {
            (e, e + 1)
        } else {
            (e - n, e - n + self.cols)
        }
    }

    /// The edge joining two adjacent cells, if they are adjacent.
    fn between(&self, a: usize, b: usize) -> Option<usize> {
        DIRS.into_iter()
            .filter_map(|d| self.edge(a, d))
            .find(|&(_, n)| n == b)
            .map(|(e, _)| e)
    }

    /// Connection mask of a cell (0 for an obstruction or an unfinished cell).
    fn conn(&self, id: usize) -> u8 {
        DIRS.into_iter()
            .filter(|&d| self.edge(id, d).is_some_and(|(e, _)| self.edges[e] == ON))
            .fold(0, |m, d| m | d)
    }

    /// Sets an edge; `None` on a contradiction.
    fn set(&mut self, e: usize, value: u8) -> Option<()> {
        if self.edges[e] != UNKNOWN {
            return (self.edges[e] == value).then_some(());
        }
        self.edges[e] = value;
        let (u, v) = self.ends(e);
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
            // Joining the two new ends would close a smaller loop
            // (unless they are the two cells of the edge just set).
            if self.on_count + 1 < self.cells
                && let Some(e2) = self.between(a, b)
                && e2 != e
            {
                self.set(e2, OFF)?;
            }
        }
        Some(())
    }

    /// Degree rule: every free cell has exactly two on edges.
    /// (Written out by hand on purpose: the same loop over `cell_edges` measured ~45 % slower.)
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

    /// Depth-first search; pushes up to `limit` solutions into `found`. Unbounded, see
    /// `Board::search`.
    pub fn solve(self, found: &mut Vec<Loop>, limit: usize) {
        // Branch on an unknown edge of a path end (fewest choices), else any unknown edge.
        let mut pick = None;
        for id in (0..self.rows * self.cols).filter(|&id| !self.blocked[id]) {
            let on = self.cell_edges(id).filter(|&e| self.edges[e] == ON).count();
            if let Some(e) = self.cell_edges(id).find(|&e| self.edges[e] == UNKNOWN) {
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
            let conn = self.conn(id);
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
        (0..self.rows * self.cols)
            .map(|id| COST_BY_CONN[self.conn(id) as usize] * weight(id / self.cols, id % self.cols))
            .sum()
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

/// `None` unless exactly one loop exists (the search stops at the second).
pub fn part_two_naive(input: &str) -> Option<u64> {
    match solutions(input, 2).as_slice() {
        [only] => Some(only.print_time()),
        _ => None,
    }
}

/// The solver of both parts, on edges like [`Loop`] but on a flat grid with a border of
/// obstructions, so every cell has four edges and no bounds checks are needed.
/// Cell `id = (r + 1) * width + c + 1`; edge `id` joins `id` and `id + 1`,
/// edge `size + id` joins `id` and `id + width` (`size` = number of cells incl. border).
#[derive(Clone)]
pub struct Board {
    width: usize,
    blocked: Vec<bool>,
    edges: Vec<u8>,
    /// Other end of the path ending at a cell; `None` in part one, which ignores loops.
    end: Option<Vec<usize>>,
    free: usize,
    on_count: usize,
    queue: Vec<usize>,
}

impl Board {
    /// Parses the board and propagates; `single_loop` adds the part-two rule that no
    /// smaller loop may close. `None` if the traces contradict each other.
    pub fn new(input: &str, single_loop: bool) -> Option<Self> {
        let rows = rows(input);
        let width = rows[0].len() + 2;
        let size = width * (rows.len() + 2);
        let cells = || {
            rows.iter().enumerate().flat_map(move |(r, row)| {
                row.iter()
                    .enumerate()
                    .map(move |(c, &b)| ((r + 1) * width + c + 1, b))
            })
        };
        let mut blocked = vec![true; size];
        for (id, b) in cells() {
            blocked[id] = b == b'#';
        }
        // Only edges between two free cells can be on; the border has none, so every
        // edge that leaves the board or touches an obstruction starts OFF.
        let mut edges = vec![OFF; 2 * size];
        for id in width..size - width {
            if !blocked[id] && !blocked[id + 1] {
                edges[id] = UNKNOWN;
            }
            if !blocked[id] && !blocked[id + width] {
                edges[size + id] = UNKNOWN;
            }
        }
        let mut board = Board {
            width,
            free: blocked.iter().filter(|&&b| !b).count(),
            blocked,
            edges,
            end: single_loop.then(|| (0..size).collect()),
            on_count: 0,
            queue: Vec::with_capacity(size),
        };
        for (id, b) in cells().filter(|&(_, b)| b != b'#' && b != b'.') {
            let conn = SHAPES[shape_index(b)].1;
            for (dir, e) in DIRS.into_iter().zip(board.edges_of(id)) {
                board.set(e, if conn & dir != 0 { ON } else { OFF }, usize::MAX)?;
            }
            // The full scan below checks every cell anyway.
            board.queue.clear();
        }
        board
            .queue
            .extend((0..size).filter(|&id| !board.blocked[id]));
        board.propagate()?;
        Some(board)
    }

    /// The four edges of a cell, in `DIRS` order: up, down, left, right.
    fn edges_of(&self, id: usize) -> [usize; 4] {
        let size = self.blocked.len();
        [size + id - self.width, size + id, id - 1, id]
    }

    fn ends(&self, e: usize) -> (usize, usize) {
        let size = self.blocked.len();
        if e < size {
            (e, e + 1)
        } else {
            (e - size, e - size + self.width)
        }
    }

    /// Sets an edge and queues both of its cells except `done` (a cell `propagate`
    /// has just finished); `None` on a contradiction.
    fn set(&mut self, e: usize, value: u8, done: usize) -> Option<()> {
        if self.edges[e] != UNKNOWN {
            return (self.edges[e] == value).then_some(());
        }
        self.edges[e] = value;
        let (u, v) = self.ends(e);
        for cell in [u, v] {
            if cell != done {
                self.queue.push(cell);
            }
        }
        if value == ON {
            self.on_count += 1;
            if let Some(end) = &mut self.end {
                let (a, b) = (end[u], end[v]);
                if a == v {
                    // Closing a loop: only allowed when it is the loop through every cell.
                    return (self.on_count == self.free).then_some(());
                }
                end[a] = b;
                end[b] = a;
                // Joining the two new ends would close a smaller loop
                // (unless they are the two cells of the edge just set).
                let (lo, hi) = (a.min(b), a.max(b));
                let closing = match hi - lo {
                    1 => Some(lo),
                    d if d == self.width => Some(self.blocked.len() + lo),
                    _ => None,
                };
                if let Some(e2) = closing
                    && e2 != e
                    && self.on_count + 1 < self.free
                {
                    self.set(e2, OFF, usize::MAX)?;
                }
            }
        }
        Some(())
    }

    fn propagate(&mut self) -> Option<()> {
        while let Some(id) = self.queue.pop() {
            if self.blocked[id] {
                continue;
            }
            let edges = self.edges_of(id);
            let on = edges.iter().filter(|&&e| self.edges[e] == ON).count();
            let unknown = edges.iter().filter(|&&e| self.edges[e] == UNKNOWN).count();
            if on > 2 || on + unknown < 2 {
                return None;
            }
            if unknown > 0 && (on == 2 || on + unknown == 2) {
                let value = if on == 2 { OFF } else { ON };
                for e in edges {
                    if self.edges[e] == UNKNOWN {
                        self.set(e, value, id)?;
                    }
                }
            }
        }
        Some(())
    }

    /// Finishes the loop by guessing when propagation alone is not enough (never on the real
    /// input). Counts up to two solutions: the board only when the loop is unique, `None` when
    /// there is none or more than one.
    pub fn solve(self) -> Option<Board> {
        let mut found = Vec::new();
        self.search(&mut found);
        if found.len() == 1 { found.pop() } else { None }
    }

    /// Depth-first search that stops once `found` holds two complete boards.
    ///
    /// Known limit: nothing bounds the search, and every guess copies the board and recurses. An
    /// unfavourable board (not the real input) may not finish: an empty 9 × 9 one was stopped after
    /// 20 s; an empty 100 × 100 one takes over 1 GB. Measurements and a remedy: `docs/day09.md`.
    fn search(self, found: &mut Vec<Board>) {
        if self.on_count == self.free {
            found.push(self);
            return;
        }
        let Some(e) = self.edges.iter().position(|&s| s == UNKNOWN) else {
            return;
        };
        for value in [ON, OFF] {
            if found.len() >= 2 {
                return;
            }
            let mut next = self.clone();
            if next.set(e, value, usize::MAX).is_some() && next.propagate().is_some() {
                next.search(found);
            }
        }
    }

    /// Sum of print times over cells whose shape is known (exactly two on edges).
    pub fn print_time(&self) -> u64 {
        let mut total = 0;
        for id in self.width..self.blocked.len() - self.width {
            if self.blocked[id] {
                continue;
            }
            let conn = DIRS
                .into_iter()
                .zip(self.edges_of(id))
                .filter(|&(_, e)| self.edges[e] == ON)
                .fold(0, |m, (d, _)| m | d);
            total += COST_BY_CONN[conn as usize] * weight(id / self.width - 1, id % self.width - 1);
        }
        total
    }
}

pub fn part_two(input: &str) -> Option<u64> {
    Some(Board::new(input, true)?.solve()?.print_time())
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::{read_file, read_file_part};

    /// A random loop through every cell of a `2m × 2n` board: each 2 × 2 block is a small
    /// loop, and the blocks are merged along a random spanning tree.
    fn random_loop(rng: &mut XorShift, m: usize, n: usize) -> Vec<Vec<u8>> {
        let (rows, cols) = (2 * m, 2 * n);
        // conn[r][c]: connection mask of each cell.
        let mut conn: Vec<Vec<u8>> = (0..rows)
            .map(|r| {
                let vertical = if r % 2 == 0 { DOWN } else { UP };
                (0..cols)
                    .map(|c| vertical | if c % 2 == 0 { RIGHT } else { LEFT })
                    .collect()
            })
            .collect();
        // Random spanning tree over the blocks (randomised depth-first search).
        let mut seen = vec![vec![false; n]; m];
        let mut stack = vec![(0, 0)];
        seen[0][0] = true;
        while let Some(&(br, bc)) = stack.last() {
            let mut next = Vec::new();
            if br > 0 && !seen[br - 1][bc] {
                next.push((br - 1, bc));
            }
            if br + 1 < m && !seen[br + 1][bc] {
                next.push((br + 1, bc));
            }
            if bc > 0 && !seen[br][bc - 1] {
                next.push((br, bc - 1));
            }
            if bc + 1 < n && !seen[br][bc + 1] {
                next.push((br, bc + 1));
            }
            if next.is_empty() {
                stack.pop();
                continue;
            }
            let (nr, nc) = next[rng.below(next.len())];
            seen[nr][nc] = true;
            stack.push((nr, nc));
            // Merging two blocks flips the same four edges around the 2 × 2 square
            // that straddles their border.
            let (ar, ac) = (br.min(nr), bc.min(nc));
            let (r, c) = if nr != br {
                (2 * ar + 1, 2 * ac)
            } else {
                (2 * ar, 2 * ac + 1)
            };
            conn[r][c] ^= RIGHT | DOWN;
            conn[r][c + 1] ^= LEFT | DOWN;
            conn[r + 1][c] ^= RIGHT | UP;
            conn[r + 1][c + 1] ^= LEFT | UP;
        }
        conn.iter()
            .map(|row| {
                row.iter()
                    .map(|&k| SHAPES.iter().find(|s| s.1 == k).unwrap().0)
                    .collect()
            })
            .collect()
    }

    /// Renders `board`, replacing each trace by `.` with probability `hide / 100`.
    fn hide(rng: &mut XorShift, board: &[Vec<u8>], hide: usize) -> String {
        let mut out = String::new();
        for row in board {
            for &b in row {
                out.push(if b != b'#' && rng.below(100) < hide {
                    '.'
                } else {
                    b as char
                });
            }
            out.push('\n');
        }
        out
    }

    /// Solved example boards plus random loops, each with random traces hidden.
    fn generated_boards() -> Vec<String> {
        let mut rng = XorShift(0x0909_2026_DEC0_0009);
        let mut solved: Vec<Vec<Vec<u8>>> = [
            read_file("examples", DAY),
            read_file_part("examples", DAY, 3),
        ]
        .iter()
        .map(|input| {
            solutions(input, 1)[0]
                .render()
                .lines()
                .map(|l| l.as_bytes().to_vec())
                .collect()
        })
        .collect();
        for _ in 0..40 {
            let (m, n) = (1 + rng.below(6), 1 + rng.below(8));
            solved.push(random_loop(&mut rng, m, n));
        }
        let mut boards = Vec::new();
        for board in &solved {
            for percent in [0, 30, 60, 80, 95] {
                boards.push(hide(&mut rng, board, percent));
            }
        }
        boards
    }

    #[test]
    fn test_random_loops_are_valid() {
        let mut rng = XorShift(7);
        for _ in 0..20 {
            let solved = random_loop(&mut rng, 3, 4);
            let board = hide(&mut rng, &solved, 0);
            assert_eq!(solutions(&board, 2).len(), 1, "{board}");
        }
    }

    #[test]
    fn test_part_one_matches_naive_on_generated_boards() {
        for board in generated_boards() {
            assert_eq!(part_one(&board), part_one_naive(&board), "{board}");
        }
    }

    #[test]
    fn test_part_two_matches_naive_on_generated_boards() {
        for board in generated_boards() {
            // A board with several possible loops has no answer in either version.
            let unique = solutions(&board, 2).len() == 1;
            let naive = part_two_naive(&board);
            assert_eq!(naive.is_some(), unique, "{board}");
            assert_eq!(part_two(&board), naive, "{board}");
        }
    }

    #[test]
    fn test_part_two_rejects_impossible_boards() {
        // A trace pointing off the board, two separate loops, an odd-sized board.
        for board in ["-\n", "F7F7\nLJLJ\n", "...\n...\n...\n"] {
            assert_eq!(part_two(board), None, "{board}");
            assert_eq!(part_two_naive(board), None, "{board}");
        }
    }

    #[test]
    fn test_part_two_rejects_several_loops() {
        // An empty 4 × 4 board has six loops through every cell: no unique answer.
        let board = "....\n....\n....\n....\n";
        assert_eq!(solutions(board, 10).len(), 6);
        assert_eq!(part_two(board), None);
        assert_eq!(part_two_naive(board), None);
        // A 2 × 4 board has only its rim.
        assert!(part_two("....\n....\n").is_some());
    }

    #[test]
    fn test_contradictory_boards() {
        for board in ["-\n", "F-\n|#\n"] {
            assert_eq!(part_one(board), None, "{board:?}");
            assert_eq!(part_one_naive(board), None, "{board:?}");
            assert_eq!(part_two(board), None, "{board:?}");
            assert_eq!(part_two_naive(board), None, "{board:?}");
        }
    }

    #[test]
    #[should_panic(expected = "rows of different lengths")]
    fn test_ragged_board_panics() {
        part_two("..\n...\n");
    }

    #[test]
    #[should_panic(expected = "empty board")]
    fn test_empty_board_panics() {
        part_one_naive("");
    }

    #[test]
    #[should_panic(expected = "unknown tile")]
    fn test_unknown_tile_panics() {
        part_one("S.\n..\n");
    }

    #[test]
    fn test_part_one_counts_only_deduced_tiles() {
        // Nothing can be deduced in the middle of an empty board; corners are forced.
        let corners = 5 + 7 * 3001 + 11 * 4 + 13 * 3004;
        assert_eq!(part_one("....\n....\n....\n....\n"), Some(corners));
    }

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
