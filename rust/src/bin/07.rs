//! Day 7: Lava Flows. Algorithm and measurements: `docs/day07.md`.
//!
//! Both parts use the shared reference algorithm (`../docs/algorithms.md`): every line is a
//! linear equation over the locations, solved by forward elimination with ±1 pivots and lazy
//! back substitution (the Ruby port's scheme), in checked `i64` fractions.

use std::collections::HashMap;

advent_of_code::solution!(7);

/// The greatest common divisor of `|a|` and `|b|`.
fn gcd(a: i64, b: i64) -> u64 {
    let (mut a, mut b) = (a.unsigned_abs(), b.unsigned_abs());
    while b != 0 {
        (a, b) = (b, a % b);
    }
    a
}

/// An exact fraction `num / den` in lowest terms with `den > 0`. Every operation is checked:
/// `None` on `i64` overflow or division by zero.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Frac {
    num: i64,
    den: i64,
}

impl Frac {
    const ZERO: Frac = Frac::int(0);
    const ONE: Frac = Frac::int(1);

    const fn int(value: i64) -> Frac {
        Frac { num: value, den: 1 }
    }

    fn new(num: i64, den: i64) -> Option<Frac> {
        if den == 0 {
            return None;
        }
        let g = i64::try_from(gcd(num, den)).ok()?;
        let (num, den) = (num / g, den / g);
        if den < 0 {
            Some(Frac {
                num: num.checked_neg()?,
                den: den.checked_neg()?,
            })
        } else {
            Some(Frac { num, den })
        }
    }

    fn sub(self, other: Frac) -> Option<Frac> {
        let g = i64::try_from(gcd(self.den, other.den)).ok()?;
        let left = self.num.checked_mul(other.den / g)?;
        let right = other.num.checked_mul(self.den / g)?;
        Frac::new(
            left.checked_sub(right)?,
            (self.den / g).checked_mul(other.den)?,
        )
    }

    fn mul(self, other: Frac) -> Option<Frac> {
        // Cancel crosswise first, so the products stay small.
        let g1 = i64::try_from(gcd(self.num, other.den)).ok()?;
        let g2 = i64::try_from(gcd(other.num, self.den)).ok()?;
        let num = (self.num / g1).checked_mul(other.num / g2)?;
        let den = (self.den / g2).checked_mul(other.den / g1)?;
        Frac::new(num, den)
    }

    fn div(self, other: Frac) -> Option<Frac> {
        self.mul(Frac::new(other.den, other.num)?)
    }
}

/// One linear equation: the sum of `coefficient × location` over `terms` equals `rhs`. The terms
/// are sorted by location (numbered in order of appearance) and have no zero coefficient. Both
/// coordinates obey the same equation, so the right-hand side is a point `[x, y]`.
#[derive(Clone, Debug)]
struct Row {
    terms: Vec<(usize, Frac)>,
    rhs: [Frac; 2],
}

impl Row {
    /// An equation from integer terms, merging a repeated location ("A is between A and B" is
    /// `A - B = 0`) and dropping zero coefficients.
    fn new(mut terms: Vec<(usize, i64)>, (x, y): (i64, i64)) -> Row {
        terms.sort_unstable();
        let mut merged: Vec<(usize, i64)> = Vec::new();
        for (location, c) in terms {
            match merged.last_mut() {
                Some(last) if last.0 == location => last.1 += c,
                _ => merged.push((location, c)),
            }
        }
        Row {
            terms: merged
                .into_iter()
                .filter(|&(_, c)| c != 0)
                .map(|(location, c)| (location, Frac::int(c)))
                .collect(),
            rhs: [Frac::int(x), Frac::int(y)],
        }
    }

    fn coefficient(&self, location: usize) -> Option<Frac> {
        self.terms.iter().find(|t| t.0 == location).map(|t| t.1)
    }

    /// `self - factor × other`, merging the two sorted term lists.
    fn subtract(&self, factor: Frac, other: &Row) -> Option<Row> {
        let mut terms = Vec::with_capacity(self.terms.len() + other.terms.len());
        let (mut i, mut j) = (0, 0);
        loop {
            let (location, value) = match (self.terms.get(i), other.terms.get(j)) {
                (Some(&(a, va)), Some(&(b, vb))) if a == b => {
                    i += 1;
                    j += 1;
                    (a, va.sub(vb.mul(factor)?)?)
                }
                (Some(&(a, va)), Some(&(b, _))) if a < b => {
                    i += 1;
                    (a, va)
                }
                (Some(&(a, va)), None) => {
                    i += 1;
                    (a, va)
                }
                (_, Some(&(b, vb))) => {
                    j += 1;
                    (b, Frac::ZERO.sub(vb.mul(factor)?)?)
                }
                (None, None) => break,
            };
            if value != Frac::ZERO {
                terms.push((location, value));
            }
        }
        let rhs = [
            self.rhs[0].sub(other.rhs[0].mul(factor)?)?,
            self.rhs[1].sub(other.rhs[1].mul(factor)?)?,
        ];
        Some(Row { terms, rhs })
    }

    fn divide(&self, c: Frac) -> Option<Row> {
        let terms = self
            .terms
            .iter()
            .map(|&(location, value)| Some((location, value.div(c)?)))
            .collect::<Option<Vec<_>>>()?;
        let rhs = [self.rhs[0].div(c)?, self.rhs[1].div(c)?];
        Some(Row { terms, rhs })
    }

    /// Subtracts the multiple of `pivot_row` (coefficient 1 at `pivot`) that removes `pivot`.
    fn cancel(&mut self, pivot: usize, pivot_row: &Row) -> Option<()> {
        if let Some(factor) = self.coefficient(pivot) {
            *self = self.subtract(factor, pivot_row)?;
        }
        Some(())
    }
}

/// The parsed input: every location name with its number, and one equation per line.
struct System<'a> {
    names: HashMap<&'a str, usize>,
    equations: Vec<Row>,
}

/// A location name: capital letters only.
fn is_name(word: &str) -> bool {
    !word.is_empty() && word.bytes().all(|b| b.is_ascii_uppercase())
}

/// `x,y`: two integers, each with an optional `+` or `-`.
fn pair(word: &str) -> Option<(i64, i64)> {
    let (x, y) = word.split_once(',')?;
    Some((x.parse().ok()?, y.parse().ok()?))
}

/// Parses the lines (shared by both versions; the same contract as the Go and Rattle ports).
/// Words are separated by whitespace, blank lines are skipped:
/// - `Z is at x,y` → `Z = (x, y)`;
/// - `Z is dx,dy from A` → `Z - A = (dx, dy)`;
/// - `Z is between A and B` → `2Z - A - B = 0`.
///
/// Anything else (including a name that is not all capital letters) is malformed: `None`.
fn parse<'a>(input: &'a str) -> Option<System<'a>> {
    let mut names: HashMap<&str, usize> = HashMap::new();
    let mut location = |word: &'a str| -> Option<usize> {
        if !is_name(word) {
            return None;
        }
        let next = names.len();
        Some(*names.entry(word).or_insert(next))
    };
    let mut equations = Vec::new();
    for line in input.lines() {
        let words: Vec<&str> = line.split_whitespace().collect();
        let equation = match words.as_slice() {
            [] => continue,
            [z, "is", "at", point] => Row::new(vec![(location(z)?, 1)], pair(point)?),
            [z, "is", delta, "from", a] => {
                Row::new(vec![(location(z)?, 1), (location(a)?, -1)], pair(delta)?)
            }
            [z, "is", "between", a, "and", b] => Row::new(
                vec![(location(z)?, 2), (location(a)?, -1), (location(b)?, -1)],
                (0, 0),
            ),
            _ => return None,
        };
        equations.push(equation);
    }
    Some(System { names, equations })
}

/// `"x,y"` if both coordinates are whole numbers.
fn coordinates([x, y]: [Frac; 2]) -> Option<String> {
    (x.den == 1 && y.den == 1).then(|| format!("{},{}", x.num, y.num))
}

/// Forward elimination: `rows[pivot]` is the row of each pivot, with coefficient 1 at its pivot
/// and none of the pivots that existed when it was added. Each new equation gets every pivot it
/// mentions substituted ([`substitute_pivots`]); a name with coefficient ±1 is preferred as its
/// pivot, so most coefficients stay integers. `None` when the lines contradict each other (an
/// equation reduces to `0 = non-zero`) or a number overflows.
fn eliminate(equations: Vec<Row>, count: usize) -> Option<Vec<Option<Row>>> {
    let mut rows: Vec<Option<Row>> = vec![None; count];
    for mut row in equations {
        substitute_pivots(&mut row, None, &mut rows)?;
        let unit = row
            .terms
            .iter()
            .find(|t| t.1.num.abs() == 1 && t.1.den == 1);
        let Some(&(pivot, c)) = unit.or(row.terms.first()) else {
            if row.rhs != [Frac::ZERO; 2] {
                return None; // 0 = something non-zero
            }
            continue;
        };
        rows[pivot] = Some(if c == Frac::ONE { row } else { row.divide(c)? });
    }
    Some(rows)
}

/// Replaces every pivot in `row` except `own` by that pivot's row. A pivot row may itself mention
/// pivots added after it, so it is brought up to date first, in place: then one pass is enough,
/// and the next reader of that row finds it done (lazy back substitution). Rows only mention
/// newer pivots, so this cannot go round in a circle. An explicit stack of rows waiting for an
/// update replaces recursion: a chain of stale rows can be long.
fn substitute_pivots(row: &mut Row, own: Option<usize>, rows: &mut [Option<Row>]) -> Option<()> {
    let mut stack: Vec<usize> = Vec::new(); // pivots whose rows are being brought up to date
    loop {
        let pivot = stack.last().copied().or(own);
        let current: &Row = match stack.last() {
            Some(&p) => rows[p].as_ref()?,
            None => row,
        };
        let stale = current
            .terms
            .iter()
            .map(|t| t.0)
            .find(|&location| Some(location) != pivot && rows[location].is_some());
        if let Some(location) = stale {
            stack.push(location); // update that row first
            continue;
        }
        // `current` mentions free names only: substitute it where it was found.
        let Some(done) = stack.pop() else {
            return Some(());
        };
        let done_row = rows[done].take()?;
        let parent: &mut Row = match stack.last() {
            Some(&p) => rows[p].as_mut()?,
            None => row,
        };
        parent.cancel(done, &done_row)?;
        rows[done] = Some(done_row);
    }
}

/// `"x,y"` of the location `name`: forward elimination, then back substitution only into the
/// one row we read. `None` if the input is malformed or contradictory, `name` is missing or not
/// determined, its coordinates are not whole numbers, or a number overflows `i64`.
pub fn locate(input: &str, name: &str) -> Option<String> {
    let system = parse(input)?;
    let mut rows = eliminate(system.equations, system.names.len())?;
    let location = *system.names.get(name)?;
    let mut row = rows[location].take()?;
    substitute_pivots(&mut row, Some(location), &mut rows)?;
    (row.terms.len() == 1).then_some(())?;
    coordinates(row.rhs)
}

/// The first straightforward version, the test oracle: textbook Gauss–Jordan elimination, where
/// every new pivot (the first name of its row) is eliminated from all earlier rows at once.
pub fn locate_naive(input: &str, name: &str) -> Option<String> {
    let system = parse(input)?;
    let mut rows: Vec<Option<Row>> = vec![None; system.names.len()];
    let mut pivots: Vec<usize> = Vec::new();
    for mut row in system.equations {
        for &p in &pivots {
            row.cancel(p, rows[p].as_ref()?)?;
        }
        let Some(&(pivot, c)) = row.terms.first() else {
            if row.rhs != [Frac::ZERO; 2] {
                return None; // 0 = something non-zero
            }
            continue;
        };
        let row = row.divide(c)?;
        for &p in &pivots {
            rows[p].as_mut()?.cancel(pivot, &row)?;
        }
        rows[pivot] = Some(row);
        pivots.push(pivot);
    }
    let row = rows[*system.names.get(name)?].as_ref()?;
    (row.terms.len() == 1).then_some(())?;
    coordinates(row.rhs)
}

pub fn part_one(input: &str) -> Option<String> {
    locate(input, "SHOVEL")
}

pub fn part_two(input: &str) -> Option<String> {
    locate(input, "X")
}

pub fn part_one_naive(input: &str) -> Option<String> {
    locate_naive(input, "SHOVEL")
}

pub fn part_two_naive(input: &str) -> Option<String> {
    locate_naive(input, "X")
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::{read_file, read_file_part};

    /// Both versions for one name.
    fn both(input: &str, name: &str) -> [Option<String>; 2] {
        [locate(input, name), locate_naive(input, name)]
    }

    fn some(point: &str) -> [Option<String>; 2] {
        [Some(point.to_string()), Some(point.to_string())]
    }

    /// A name from a prefix and a number, in capital letters only (digit `d` becomes the `d`-th
    /// letter), e.g. `name("N", 12)` = `"NBC"`.
    fn name(prefix: &str, k: usize) -> String {
        let letters: String = k
            .to_string()
            .bytes()
            .map(|d| char::from(b'A' + (d - b'0')))
            .collect();
        format!("{prefix}{letters}")
    }

    #[test]
    fn test_part_one() {
        let input = read_file("examples", DAY);
        assert_eq!(both(&input, "SHOVEL"), some("10185,13797"));
        // Intermediate locations of the example.
        assert_eq!(both(&input, "B"), some("10623,13546"));
        assert_eq!(both(&input, "D"), some("10501,13717"));
        assert_eq!(both(&input, "C"), some("10410,13777"));
        assert_eq!(both(&input, "G"), [None, None]); // H is not defined
    }

    #[test]
    fn test_part_two() {
        // The puzzle has no example for part two; `07-2.txt` is our own. `X` is never defined:
        // `W` is between `C` and `X` and also between `C` and `T`, so `X` must equal `T`.
        let input = read_file_part("examples", DAY, 2);
        assert_eq!(both(&input, "X"), some("10,7"));
        assert_eq!(both(&input, "SHOVEL"), some("9,5"));
        // P = (Q + C) / 2 and Q = (P + T) / 2 together give 3P = T + 2C.
        assert_eq!(both(&input, "P"), some("10,5"));
        assert_eq!(both(&input, "Q"), some("10,6"));
        // W = (C + T) / 2 lies on a half-integer coordinate: determined, but not an answer.
        assert_eq!(both(&input, "W"), [None, None]);
        // The part-one example has no `X`.
        let example = read_file("examples", DAY);
        assert_eq!([part_two(&example), part_two_naive(&example)], [None, None]);
    }

    #[test]
    fn test_determined_locations() {
        for (input, expected) in [
            ("SHOVEL is at 1,2\nSHOVEL is at 1,2", "1,2"), // consistent duplicate
            (
                "A is at 0,0\nB is at 4,4\nSHOVEL is between A and B\nSHOVEL is +2,+2 from A",
                "2,2",
            ),
            ("A is at 5,5\nSHOVEL is between SHOVEL and A", "5,5"), // SHOVEL = A
            ("A is at 5,5\nSHOVEL is between A and A", "5,5"),
            ("SHOVEL is at 3,-4\nSHOVEL is +0,-0 from SHOVEL", "3,-4"), // 0 = 0
            // Backwards through an offset and a midpoint.
            ("A is +1,+1 from SHOVEL\nA is at 1,1", "0,0"),
            (
                "Y is at 4,6\nY is between SHOVEL and Z\nZ is at 2,2",
                "6,10",
            ),
            // Needs elimination: A = (B + C) / 2 and B = (A + D) / 2 give 3A = D + 2C.
            (
                "A is between B and C\nB is between A and D\nC is at 0,0\nD is at 6,3\n\
                 SHOVEL is +1,+1 from A",
                "3,2",
            ),
            // A half-integer intermediate point (M = 0.5,0.5) and a whole-number answer.
            (
                "A is at 0,0\nB is at 1,1\nM is between A and B\nM is between SHOVEL and C\n\
                 C is at 0,0",
                "1,1",
            ),
            // A cycle that is consistent but undetermined does not matter.
            (
                "A is at 2,2\nA is +2,+2 from O\nO is at 0,0\nB is +1,+0 from C\n\
                 C is -1,+0 from B\nSHOVEL is between A and O",
                "1,1",
            ),
            // Coordinates up to ±`i64::MAX` are accepted (`i64::MIN` overflows when it is
            // negated during substitution).
            (
                "A is at 9223372036854775807,-9223372036854775807\nSHOVEL is +0,+0 from A",
                "9223372036854775807,-9223372036854775807",
            ),
        ] {
            assert_eq!(both(input, "SHOVEL"), some(expected), "{input}");
        }
    }

    #[test]
    fn test_no_answer() {
        for input in [
            "",
            "\n\r\n",
            "A is at 1,1",                                          // no SHOVEL
            "SHOVEL is +1,+1 from A",                               // A is free
            "SHOVEL is between A and B\nA is at 0,0",               // B is free
            "SHOVEL is between A and B\nA is between SHOVEL and B", // three free names
            "A is at 0,0\nB is at 1,1\nSHOVEL is between A and B",  // (1/2, 1/2)
            // Contradictions, wherever they are.
            "SHOVEL is at 1,2\nSHOVEL is at 1,3",
            "SHOVEL is +1,+0 from SHOVEL",
            "SHOVEL is at 1,2\nQ is +1,+1 from R\nR is +1,+1 from Q",
            "SHOVEL is at 1,1\nY is at 0,0\nY is at 0,1",
            // Exactly halfway between (0,0) and (1,0) is not a grid point, so it contradicts
            // the direct location (the old forward propagation treated it as unknown).
            "SHOVEL is between A and B\nA is at 0,0\nB is at 1,0\nSHOVEL is at 7,7",
            // A contradiction found only by elimination.
            "W is between C and SHOVEL\nW is between C and T\nT is at 1,1\nSHOVEL is at 2,2",
        ] {
            assert_eq!(both(input, "SHOVEL"), [None, None], "{input:?}");
        }
    }

    #[test]
    fn test_parser() {
        // CRLF, blank lines, extra whitespace, a leading `+` and a long name.
        let input = "\r\n  LONGLONGNAMEWITHMORETHANEIGHTLETTERS   is at +4,-6 \r\n\r\n\
                     X is between LONGLONGNAMEWITHMORETHANEIGHTLETTERS and \
                     LONGLONGNAMEWITHMORETHANEIGHTLETTERS\r\n\
                     SHOVEL\tis -0,+1 from X\r\n";
        assert_eq!(both(input, "SHOVEL"), some("4,-5"));
        for bad in [
            "SHOVEL is at 1",
            "SHOVEL is at 1,x",
            "SHOVEL is at 1,2,3",
            "shovel is at 1,2",
            "S1 is at 1,2",
            "SHOVEL at 1,2",
            "SHOVEL is +1,+1 to A",
            "SHOVEL is between A or B",
            "SHOVEL is between A",
            "SHOVEL is at 1,2 now",
            "SHOVEL is 1 from A",
            "SHOVEL is near X",
            "SHOVEL is at 9223372036854775808,0",
        ] {
            assert_eq!(both(bad, "SHOVEL"), [None, None], "{bad}");
        }
    }

    #[test]
    fn test_overflow_is_none() {
        // A chain of offsets whose sum exceeds `i64`: `None` (not a panic) in both versions.
        let mut input = String::from("SHOVEL is at 1,1\nAA is at 0,0");
        for i in 1..=11 {
            let (here, before) = (name("A", i), name("A", i - 1));
            input += &format!("\n{here} is +900000000000000000,+0 from {before}");
        }
        assert_eq!(both(&input, "SHOVEL"), [None, None]);
        // Ten links still fit.
        let fits = input.rsplit_once('\n').unwrap().0;
        assert_eq!(both(fits, "SHOVEL"), some("1,1"));
        // A_k = 2 A_(k-1) - B: A_70 = 1 - 2^70 is far beyond `i64` (the Go port's test).
        let mut input = String::from("A is at 0,0\nB is at 1,0\nAA is at 0,0\n");
        for k in 1..=70 {
            input += &format!("{} is between {} and B\n", name("A", k - 1), name("A", k));
        }
        input += &format!("SHOVEL is +0,+0 from {}\n", name("A", 70));
        assert_eq!(both(&input, "SHOVEL"), [None, None]);
        // Halving 70 times instead: the denominator 2^70 overflows too.
        let mut input = String::from("AA is at 0,0\nB is at 1,0\n");
        for k in 1..=70 {
            input += &format!("{} is between {} and B\n", name("A", k), name("A", k - 1));
        }
        input += &format!("SHOVEL is +0,+0 from {}\n", name("A", 70));
        assert_eq!(both(&input, "SHOVEL"), [None, None]);
    }

    #[test]
    fn test_long_chain_of_stale_rows() {
        // Each line refers to the next name, so the first pivot row goes stale again and again;
        // the explicit stack handles the long chain.
        let mut input = String::new();
        for k in 0..5000 {
            input += &format!("{} is +1,+0 from {}\n", name("A", k), name("A", k + 1));
        }
        input += &format!("{} is at 0,0\nSHOVEL is +0,+0 from AA\n", name("A", 5000));
        assert_eq!(part_one(&input).as_deref(), Some("5000,0"));
    }

    #[test]
    fn test_frac() {
        let half = Frac::new(1, 2).unwrap();
        assert_eq!(Frac::new(-3, -6), Some(half));
        assert_eq!(Frac::new(3, -6), Some(Frac { num: -1, den: 2 }));
        assert_eq!(half.mul(Frac::int(2)), Some(Frac::ONE));
        assert_eq!(Frac::ONE.sub(half), Some(half));
        assert_eq!(Frac::ONE.div(Frac::ZERO), None);
        assert_eq!(Frac::int(i64::MIN).sub(Frac::ONE), None); // overflow
        assert_eq!(Frac::int(i64::MIN).mul(Frac::int(-1)), None);
        // Crosswise cancelling keeps intermediate results in range.
        let big_half = Frac::new(i64::MAX, 2).unwrap();
        assert_eq!(big_half.mul(Frac::int(2)), Some(Frac::int(i64::MAX)));
        assert_eq!(big_half.mul(Frac::int(3)), None); // 3 × MAX / 2 doesn't fit
    }

    /// A random system built from a hidden true location of every name, so alternative rules
    /// agree; some names are hidden (only reachable backwards or by elimination), some are
    /// unrelated, some rules form cycles, and sometimes a wrong rule makes the whole input
    /// contradictory or a midpoint falls between grid points.
    fn random_input(rng: &mut XorShift, wanted: &str) -> String {
        let count = 2 + rng.below(14);
        let mut names: Vec<String> = vec![wanted.into()];
        names.extend((1..count).map(|i| name("N", i)));
        let mut truth: Vec<(i64, i64)> = (0..count)
            .map(|_| (rng.below(21) as i64 - 10, rng.below(21) as i64 - 10))
            .collect();
        let mut lines = Vec::new();
        for _ in 0..count + rng.below(count + 1) {
            let target = rng.below(names.len());
            let (x, y) = truth[target];
            let other = rng.below(names.len());
            let (ox, oy) = truth[other];
            let line = match rng.below(10) {
                // Rarely `at` for the wanted name itself, otherwise the answer is trivial.
                0..=1 if target != 0 || rng.below(4) == 0 => {
                    format!("{} is at {x},{y}", names[target])
                }
                0..=4 => format!(
                    "{} is {:+},{:+} from {}",
                    names[target],
                    x - ox,
                    y - oy,
                    names[other]
                ),
                5..=6 => {
                    // A new name mirrored through the target; often without any own rule.
                    let mirror = name("M", names.len());
                    names.push(mirror.clone());
                    truth.push((2 * x - ox, 2 * y - oy));
                    format!("{} is between {} and {mirror}", names[target], names[other])
                }
                _ => {
                    // The target as a midpoint of two existing names (if it is one).
                    let third = rng.below(names.len());
                    let (tx, ty) = truth[third];
                    if (ox + tx, oy + ty) == (2 * x, 2 * y) {
                        let (a, b) = (&names[other], &names[third]);
                        format!("{} is between {a} and {b}", names[target])
                    } else {
                        // Otherwise the mirror image of `third` through `other` as a new name.
                        let mirror = name("M", names.len());
                        names.push(mirror.clone());
                        truth.push((2 * ox - tx, 2 * oy - ty));
                        format!("{} is between {} and {mirror}", names[other], names[third])
                    }
                }
            };
            lines.push(line);
        }
        // Make a few names known directly, so that something can be determined at all.
        for _ in 0..1 + rng.below(3) {
            let target = 1 + rng.below(names.len() - 1);
            let (x, y) = truth[target];
            lines.push(format!("{} is at {x},{y}", names[target]));
        }
        lines.push("CYCLEA is +1,+0 from CYCLEB\nCYCLEB is between CYCLEA and NOWHERE".into());
        if rng.below(6) == 0 {
            let target = rng.below(names.len());
            lines.push(format!("{} is at 99,99", names[target]));
        }
        if rng.below(6) == 0 {
            let target = rng.below(names.len());
            let odd = format!(
                "ODDA is at 0,0\nODDB is at 1,0\n{} is between ODDA",
                names[target]
            );
            lines.push(odd + " and ODDB");
        }
        rng.shuffle(&mut lines);
        lines.join("\n")
    }

    #[test]
    fn test_reference_matches_naive_on_random_inputs() {
        let mut rng = XorShift(0x2545_F491_4F6C_DD1D);
        let (mut found, mut none) = (0, 0);
        for round in 0..1000 {
            let wanted = if round % 2 == 0 { "SHOVEL" } else { "X" };
            let input = random_input(&mut rng, wanted);
            // Compare every name's location, not just the wanted one.
            let names = parse(&input).unwrap().names;
            for name in names.keys() {
                assert_eq!(locate(&input, name), locate_naive(&input, name), "{input}");
            }
            let answer = if round % 2 == 0 {
                [part_one(&input), part_one_naive(&input)]
            } else {
                [part_two(&input), part_two_naive(&input)]
            };
            assert_eq!(answer[0], answer[1], "{input}");
            match answer[0] {
                Some(_) => found += 1,
                None => none += 1,
            }
        }
        // Both outcomes must really occur, otherwise the test proves little.
        assert!(found > 100 && none > 100, "found = {found}, none = {none}");
    }
}
