//! Day 6: Obscured Airfield. Algorithm and measurements: `docs/day06.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): the wiring is laid
//! out row by row and checked against the full square grid (as in the Go port), then part two
//! tries the 8 turns and flips of the grid against the three anchors.

use std::collections::{HashMap, HashSet, VecDeque};

advent_of_code::solution!(6);

/// A point of the plane `(x, y)`; a grid cell becomes the point `(column, row)`.
pub type Point = (i64, i64);

/// A light that must end up at a given point: (light ID, point).
pub type Anchor = (u64, Point);

/// Lights `1`, `2` and `3` fix the placement of the grid (from the puzzle text).
pub const ANCHORS: [Anchor; 3] = [(1, (47, 30)), (2, (29, 59)), (3, (56, 35))];

/// The light whose position part two asks for.
pub const TARGET: u64 = 2026;

/// A grid cell `(row, column)`.
type Cell = (usize, usize);

/// A verified `n` × `n` grid: the ID of the light on every cell (`lights[row * n + column]`)
/// and the cell of every light (`cells[index[id]]`).
pub struct Grid {
    n: usize,
    lights: Vec<u64>,
    index: HashMap<u64, usize>,
    cells: Vec<Cell>,
}

/// A light ID: decimal digits only (`str::parse` would also accept a leading `+`).
fn light_id(text: &str) -> Option<u64> {
    if text.is_empty() || !text.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    text.parse().ok()
}

/// One wiring line `ID-ID,ID,...`: the light and the (non-empty) list it is wired to.
fn wiring_line(line: &str) -> Option<(u64, Vec<u64>)> {
    let (head, list) = line.split_once('-')?;
    let others = list
        .split(',')
        .map(light_id)
        .collect::<Option<Vec<u64>>>()?;
    Some((light_id(head)?, others))
}

/// The side `n` of an `n` × `n` grid with this many lights and wires.
fn side(lights: usize, wires: usize) -> Option<usize> {
    let n = lights.isqrt();
    if n == 0 {
        return None;
    }
    (n * n == lights && wires == 2 * n * (n - 1)).then_some(n)
}

fn adjacent((r1, c1): Cell, (r2, c2): Cell) -> bool {
    r1.abs_diff(r2) + c1.abs_diff(c2) == 1
}

/// The wiring with lights numbered `0..` in order of appearance.
struct Wiring {
    ids: Vec<u64>,
    index: HashMap<u64, usize>,
    neighbours: Vec<Vec<usize>>,
    wires: usize,
}

/// Parses the input (the input format is shared by both versions):
/// - every whitespace-separated word is one line `ID-ID,ID,...` with a non-empty list;
/// - IDs are unsigned decimal numbers; an empty item or a light wired to itself is malformed;
/// - a wire listed from both ends (or twice) counts once;
/// - a fifth wire on a light cannot be a grid; an empty input has no answer.
fn parse(input: &str) -> Option<Wiring> {
    let mut wiring = Wiring {
        ids: Vec::new(),
        index: HashMap::new(),
        neighbours: Vec::new(),
        wires: 0,
    };
    let node = |id: u64, wiring: &mut Wiring| {
        *wiring.index.entry(id).or_insert_with(|| {
            wiring.ids.push(id);
            wiring.neighbours.push(Vec::new());
            wiring.ids.len() - 1
        })
    };
    for line in input.split_whitespace() {
        let (head, others) = wiring_line(line)?;
        let a = node(head, &mut wiring);
        for other in others {
            let b = node(other, &mut wiring);
            if a == b {
                return None;
            }
            if wiring.neighbours[a].contains(&b) {
                continue;
            }
            if wiring.neighbours[a].len() == 4 || wiring.neighbours[b].len() == 4 {
                return None;
            }
            wiring.neighbours[a].push(b);
            wiring.neighbours[b].push(a);
            wiring.wires += 1;
        }
    }
    (!wiring.ids.is_empty()).then_some(wiring)
}

/// Lays the grid out row by row. Row 0 runs along an edge from a corner (the first light with
/// two wires): each next light is the first unplaced neighbour with at most three wires. Every
/// later light is the first unplaced neighbour of the light above it; in a grid it is the only
/// one, and the final check that every wire joins adjacent cells rejects any wiring where the
/// choice mattered. With `n²` lights placed once each, all wires adjacent and `2n(n-1)` wires,
/// the wiring is exactly the grid. O(lights).
pub fn layout(input: &str) -> Option<Grid> {
    let wiring = parse(input)?;
    let n = side(wiring.ids.len(), wiring.wires)?;
    let neighbours = &wiring.neighbours;
    let mut at = Vec::with_capacity(n * n); // light index at position row * n + column
    let mut placed = vec![false; n * n];
    let corner = neighbours.iter().position(|list| list.len() == 2)?;
    at.push(corner);
    placed[corner] = true;
    for pos in 1..n * n {
        // Along row 0 from the left neighbour, below it from the light above.
        let (from, max_wires) = if pos < n {
            (at[pos - 1], 3)
        } else {
            (at[pos - n], 4)
        };
        let next = *neighbours[from]
            .iter()
            .find(|&&nb| !placed[nb] && neighbours[nb].len() <= max_wires)?;
        at.push(next);
        placed[next] = true;
    }
    let mut cell = vec![(0, 0); n * n];
    for (pos, &light) in at.iter().enumerate() {
        cell[light] = (pos / n, pos % n);
    }
    for (a, list) in neighbours.iter().enumerate() {
        if !list.iter().all(|&b| adjacent(cell[a], cell[b])) {
            return None;
        }
    }
    Some(Grid {
        n,
        lights: at.iter().map(|&light| wiring.ids[light]).collect(),
        index: wiring.index,
        cells: cell,
    })
}

/// First straightforward version of the layout, the test oracle: neighbour sets in a map, a
/// corner `c0` (two wires, smallest ID) and a corner `c1` at distance `n - 1` from it (smallest
/// ID again). A light at row `r`, column `c` is `r + c` wires from `c0` and `r + (n-1-c)` from
/// `c1`, which gives `r` and `c` from two breadth-first searches; then the same checks.
pub fn layout_naive(input: &str) -> Option<Grid> {
    let mut neighbours: HashMap<u64, HashSet<u64>> = HashMap::new();
    for line in input.split_whitespace() {
        let (a, others) = wiring_line(line)?;
        for b in others {
            if a == b {
                return None;
            }
            neighbours.entry(a).or_default().insert(b);
            neighbours.entry(b).or_default().insert(a);
        }
    }
    let wires = neighbours.values().map(HashSet::len).sum::<usize>() / 2;
    let n = side(neighbours.len(), wires)?;
    let mut ids: Vec<u64> = neighbours.keys().copied().collect();
    ids.sort_unstable();
    let corner = |dist: Option<&HashMap<u64, usize>>| {
        ids.iter().copied().find(|id| {
            neighbours[id].len() == 2 && dist.is_none_or(|d| d.get(id) == Some(&(n - 1)))
        })
    };
    let c0 = corner(None)?;
    let d0 = distances(&neighbours, c0);
    let c1 = corner(Some(&d0)).filter(|&c| c != c0)?;
    let d1 = distances(&neighbours, c1);
    let mut cells = Vec::with_capacity(n * n);
    let mut lights = vec![None; n * n];
    for &id in &ids {
        let (a, b) = (*d0.get(&id)?, *d1.get(&id)?);
        // Twice the row is a + b - (n-1), twice the column a - b + (n-1).
        let (two_r, two_c) = ((a + b).checked_sub(n - 1)?, (a + n - 1).checked_sub(b)?);
        let (r, c) = (two_r / 2, two_c / 2);
        if two_r % 2 != 0 || two_c % 2 != 0 || r >= n || c >= n || lights[r * n + c].is_some() {
            return None;
        }
        lights[r * n + c] = Some(id);
        cells.push((r, c));
    }
    let index: HashMap<u64, usize> = ids.iter().enumerate().map(|(i, &id)| (id, i)).collect();
    let cell = |id: &u64| cells[index[id]];
    for (a, list) in &neighbours {
        if !list.iter().all(|b| adjacent(cell(a), cell(b))) {
            return None;
        }
    }
    Some(Grid {
        n,
        lights: lights.into_iter().collect::<Option<Vec<u64>>>()?,
        index,
        cells,
    })
}

/// Breadth-first search: the number of wires from `start` to every reachable light.
fn distances(neighbours: &HashMap<u64, HashSet<u64>>, start: u64) -> HashMap<u64, usize> {
    let mut dist = HashMap::from([(start, 0)]);
    let mut queue = VecDeque::from([start]);
    while let Some(light) = queue.pop_front() {
        let next = dist[&light] + 1;
        for &nb in &neighbours[&light] {
            if let std::collections::hash_map::Entry::Vacant(entry) = dist.entry(nb) {
                entry.insert(next);
                queue.push_back(nb);
            }
        }
    }
    dist
}

/// The ID of the light in the middle; an even side has none.
pub fn middle(grid: &Grid) -> Option<u64> {
    let half = grid.n / 2;
    (grid.n % 2 == 1).then(|| grid.lights[half * grid.n + half])
}

pub fn part_one(input: &str) -> Option<u64> {
    middle(&layout(input)?)
}

pub fn part_one_naive(input: &str) -> Option<u64> {
    middle(&layout_naive(input)?)
}

/// One of the 8 turns and flips of the square (`k` in `0..8`), applied to `(x, y)`.
fn orient(k: usize, (x, y): Point) -> Point {
    let (u, v) = if k & 4 == 0 { (x, y) } else { (y, x) };
    let u = if k & 1 == 0 { u } else { -u };
    let v = if k & 2 == 0 { v } else { -v };
    (u, v)
}

/// Where light `target` ends up once the grid is turned or flipped and shifted so that the
/// three anchors land on their points. For each of the 8 orientations the first anchor fixes
/// the shift and the other two must fit. Several fitting orientations must agree on the target
/// (they do when the anchors fix it, e.g. a target on the line of collinear anchors); a missing
/// light, no fit, two different answers or an overflow give `None`.
pub fn locate(grid: &Grid, anchors: &[Anchor; 3], target: u64) -> Option<Point> {
    let point = |id: u64| {
        let (row, col) = grid.cells[*grid.index.get(&id)?];
        Some((i64::try_from(col).ok()?, i64::try_from(row).ok()?))
    };
    let from = [
        point(anchors[0].0)?,
        point(anchors[1].0)?,
        point(anchors[2].0)?,
    ];
    let target = point(target)?;
    let mut found = None;
    for k in 0..8 {
        let first = orient(k, from[0]);
        let shift = (
            anchors[0].1.0.checked_sub(first.0)?,
            anchors[0].1.1.checked_sub(first.1)?,
        );
        let place = |p: Point| {
            let p = orient(k, p);
            Some((p.0.checked_add(shift.0)?, p.1.checked_add(shift.1)?))
        };
        if place(from[1])? == anchors[1].1 && place(from[2])? == anchors[2].1 {
            let at = place(target)?;
            if found.is_some_and(|f| f != at) {
                return None;
            }
            found = Some(at);
        }
    }
    found
}

pub fn part_two(input: &str) -> Option<String> {
    let (x, y) = locate(&layout(input)?, &ANCHORS, TARGET)?;
    Some(format!("{x},{y}"))
}

pub fn part_two_naive(input: &str) -> Option<String> {
    let (x, y) = locate(&layout_naive(input)?, &ANCHORS, TARGET)?;
    Some(format!("{x},{y}"))
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift as Rng;
    use advent_of_code::template::read_file;

    #[test]
    fn test_part_one() {
        let input = read_file("examples", DAY);
        assert_eq!(part_one(&input), Some(6));
        assert_eq!(part_one_naive(&input), Some(6));
    }

    #[test]
    fn test_part_one_5x5() {
        // IDs 1..=25 row by row, wires listed only once (from the lower ID).
        let mut lines = Vec::new();
        for id in 1..=25u64 {
            let mut others = Vec::new();
            if id % 5 != 0 {
                others.push((id + 1).to_string());
            }
            if id <= 20 {
                others.push((id + 5).to_string());
            }
            // Light 25 has nothing left to list; an empty list would be malformed.
            if !others.is_empty() {
                lines.push(format!("{id}-{}", others.join(",")));
            }
        }
        assert_eq!(part_one(&lines.join("\n")), Some(13));
    }

    #[test]
    fn test_part_one_rejects_even_grid() {
        assert_eq!(part_one("1-2,3\n4-2,3"), None); // 2x2: no single middle light
    }

    /// A `width` × `height` grid with distinct random IDs (gaps between them, all
    /// `>= min_id`), every wire listed once from a random end, lines in random order. Returns
    /// the input and the IDs row by row (`ids[row * width + column]`).
    fn generate(width: usize, height: usize, min_id: u64, rng: &mut Rng) -> (String, Vec<u64>) {
        let mut ids: Vec<u64> = (0..width * height)
            .map(|i| min_id + 3 * i as u64 + rng.next() % 3)
            .collect();
        rng.shuffle(&mut ids);
        let id = |row: usize, col: usize| ids[row * width + col];
        let mut lists: HashMap<u64, Vec<u64>> = HashMap::new();
        for row in 0..height {
            for col in 0..width {
                let mut wire = |a: u64, b: u64| {
                    let (from, to) = if rng.next().is_multiple_of(2) {
                        (a, b)
                    } else {
                        (b, a)
                    };
                    lists.entry(from).or_default().push(to);
                };
                if col + 1 < width {
                    wire(id(row, col), id(row, col + 1));
                }
                if row + 1 < height {
                    wire(id(row, col), id(row + 1, col));
                }
            }
        }
        let mut lines: Vec<String> = lists
            .iter()
            .map(|(light, others)| {
                let others: Vec<String> = others.iter().map(u64::to_string).collect();
                format!("{light}-{}", others.join(","))
            })
            .collect();
        lines.sort(); // `HashMap` order differs between runs; sort first to stay deterministic
        rng.shuffle(&mut lines);
        (lines.join("\n"), ids)
    }

    #[test]
    fn test_part_one_matches_naive_on_generated_grids() {
        let mut rng = Rng(1);
        for side in [3, 5, 7, 9, 15, 41] {
            for min_id in [1, 1 << 20, 1 << 40] {
                let (input, ids) = generate(side, side, min_id, &mut rng);
                let expected = Some(ids[(side / 2) * side + side / 2]);
                assert_eq!(part_one_naive(&input), expected, "{side}x{side}");
                assert_eq!(part_one(&input), expected, "{side}x{side}, min ID {min_id}");
            }
        }
    }

    #[test]
    fn test_part_one_rejects_even_and_non_square_grids() {
        let mut rng = Rng(7);
        // 27×3 has 81 = 9² lights, but too few wires for a 9×9 grid.
        for (width, height) in [(2, 2), (4, 4), (6, 6), (1, 9), (5, 3), (27, 3)] {
            let (input, _) = generate(width, height, 1, &mut rng);
            assert_eq!(part_one(&input), None, "{width}x{height}");
            assert_eq!(part_one_naive(&input), None, "{width}x{height}");
        }
    }

    #[test]
    fn test_part_one_rejects_malformed_input() {
        for input in [
            "",
            "1-",                     // an empty list
            "1-2-3",                  // second dash
            "1,2",                    // no dash
            "x-1",                    // not a number
            "1-2,x",                  // not a number in the list
            "1-2,,3",                 // an empty item
            "1-+2",                   // a sign
            "99999999999999999999-1", // does not fit `u64`
            "1-1",                    // wire to itself
            "1-2,3,4,5,6",            // five wires: not a grid
        ] {
            assert_eq!(part_one(input), None, "{input:?}");
            assert_eq!(part_one_naive(input), None, "{input:?}");
        }
    }

    #[test]
    fn test_part_one_whitespace_and_repeated_wires() {
        let example = read_file("examples", DAY);
        let crlf = format!("\r\n{}\r\n\r\n", example.trim().replace('\n', "\r\n"));
        // A wire listed from both ends counts once.
        let repeated = format!("{}\n9-6", example.trim());
        for input in [crlf, repeated] {
            assert_eq!(part_one(&input), Some(6), "{input:?}");
            assert_eq!(part_one_naive(&input), Some(6), "{input:?}");
        }
    }

    /// The part-two example: the example grid with lights 1, 2, 3 at these positions.
    const EXAMPLE_ANCHORS: [Anchor; 3] = [(1, (11, 20)), (2, (10, 22)), (3, (12, 20))];

    /// Part two with both layouts on one input.
    fn locate_both(input: &str, anchors: &[Anchor; 3], target: u64) -> [Option<Point>; 2] {
        [
            layout_naive(input).and_then(|g| locate(&g, anchors, target)),
            layout(input).and_then(|g| locate(&g, anchors, target)),
        ]
    }

    #[test]
    fn test_part_two_example() {
        let example = read_file("examples", DAY);
        // Every light of the example (worked out by hand from the picture in the puzzle).
        for (id, expected) in [
            (4, (10, 20)),
            (9, (10, 21)),
            (2, (10, 22)),
            (1, (11, 20)),
            (6, (11, 21)),
            (5, (11, 22)),
            (3, (12, 20)),
            (8, (12, 21)),
            (7, (12, 22)),
        ] {
            let both = locate_both(&example, &EXAMPLE_ANCHORS, id);
            assert_eq!(both, [Some(expected); 2], "light {id}");
        }
    }

    #[test]
    fn test_part_two() {
        // The real anchors do not fit the 3 × 3 example (lights 1 and 3 would be too far
        // apart), so there is no answer.
        let example = read_file("examples", DAY);
        assert_eq!(part_two(&example), None);
        assert_eq!(part_two_naive(&example), None);
    }

    #[test]
    fn test_part_two_edge_cases() {
        let example = read_file("examples", DAY);
        let with_anchor = |id: u64, at: Point| [(1, (11, 20)), (2, (10, 22)), (id, at)];
        // 4, 1, 3 form the left column: collinear, so a grid flipped along it fits too.
        let column = [(4, (0, 0)), (1, (0, 1)), (3, (0, 2))];
        for (anchors, target, expected, why) in [
            (EXAMPLE_ANCHORS, 1, Some((11, 20)), "target is an anchor"),
            (EXAMPLE_ANCHORS, 10, None, "target is not a light"),
            (with_anchor(10, (12, 20)), 7, None, "anchor is not a light"),
            (column, 7, None, "collinear anchors, two placements"),
            (
                column,
                1,
                Some((0, 1)),
                "collinear anchors, target on the line",
            ),
            (
                [(1, (0, 0)), (1, (0, 0)), (3, (1, 0))],
                7,
                None,
                "repeated anchor",
            ),
            (with_anchor(3, (13, 20)), 7, None, "twice the distance"),
            (with_anchor(3, (12, 21)), 7, None, "skewed grid"),
            (
                [(1, (i64::MAX, 0)), (2, (0, 0)), (3, (0, 0))],
                7,
                None,
                "overflow",
            ),
        ] {
            assert_eq!(
                locate_both(&example, &anchors, target),
                [expected; 2],
                "{why}"
            );
        }
    }

    #[test]
    fn test_part_two_rejects_broken_grids() {
        let example = read_file("examples", DAY);
        for input in [
            "",
            "1-2,x",
            "1-2,3,4,5,6",
            &format!("{}\n4-6", example.trim()), // extra diagonal wire
            &format!("{}\n4-2", example.trim()), // two corners joined
            &format!("{}\n1-5", example.trim()), // across the middle row
            &example.replace("7-8\n", ""),       // missing wire
            &format!("{}\n10-11", example.trim()), // a second, separate piece
            "1-2\n2-3\n3-1",                     // a triangle
            "1-2\n2-3",                          // a path
        ] {
            assert_eq!(
                locate_both(input, &EXAMPLE_ANCHORS, 7),
                [None; 2],
                "{input:?}"
            );
        }
    }

    #[test]
    fn test_part_two_matches_naive_on_generated_grids() {
        let collinear =
            |[a, b, c]: [Point; 3]| (b.0 - a.0) * (c.1 - a.1) == (b.1 - a.1) * (c.0 - a.0);
        let mut rng = Rng(42);
        for side in [2, 3, 4, 9, 41] {
            for min_id in [1, 1 << 20, 1 << 40] {
                for k in 0..8 {
                    let (input, ids) = generate(side, side, min_id, &mut rng);
                    let at = |i: usize| ((i % side) as i64, (i / side) as i64);
                    // Random anchors that are not on one line, a random target and shift.
                    let mut picks = [0; 3];
                    while {
                        picks = picks.map(|_| rng.below(ids.len()));
                        collinear(picks.map(at))
                    } {}
                    let target = rng.below(ids.len());
                    let shift = (rng.below(2001) as i64 - 1000, rng.below(2001) as i64 - 1000);
                    let world = |i: usize| {
                        let (x, y) = orient(k, at(i));
                        (x + shift.0, y + shift.1)
                    };
                    let anchors = picks.map(|i| (ids[i], world(i)));
                    let both = locate_both(&input, &anchors, ids[target]);
                    let what = format!("{side}x{side}, min ID {min_id}, orientation {k}");
                    assert_eq!(both, [Some(world(target)); 2], "{what}");
                }
            }
        }
    }
}
