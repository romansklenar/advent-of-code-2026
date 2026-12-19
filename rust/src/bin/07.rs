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

/// The best variant for the "best per language" benchmark: the earlier optimised version,
/// restored from commit `90e72ff` (see `docs/day07.md`). Part one propagates forwards with a
/// worklist over interned names; part two puts `at`/`from` lines into a weighted union-find and
/// solves only the `between` lines by sparse elimination in `num_rational::Ratio<i64>`.
pub mod best {
    use advent_of_code::fx::FxHashMap;
    use num_traits::{CheckedAdd, CheckedDiv, CheckedMul, CheckedSub, Zero};

    /// A location `(x, y)`.
    type Point = (i64, i64);

    #[derive(Debug, Clone, PartialEq, Eq)]
    pub enum Rule<'a> {
        At(Point),
        Offset(Point, &'a str),
        Between(&'a str, &'a str),
    }

    /// The non-empty, trimmed lines of the input.
    fn lines(input: &str) -> impl Iterator<Item = &str> {
        input.lines().map(str::trim).filter(|l| !l.is_empty())
    }

    /// `a + b`, `None` if a coordinate overflows `i64` (checked point arithmetic, like [`Ratio`]).
    #[inline(always)]
    fn add((ax, ay): Point, (bx, by): Point) -> Option<Point> {
        Some((ax.checked_add(bx)?, ay.checked_add(by)?))
    }

    /// `a - b`, `None` on `i64` overflow.
    fn sub((ax, ay): Point, (bx, by): Point) -> Option<Point> {
        Some((ax.checked_sub(bx)?, ay.checked_sub(by)?))
    }

    /// `c × p`, `None` on `i64` overflow.
    fn scale(c: i64, (x, y): Point) -> Option<Point> {
        Some((c.checked_mul(x)?, c.checked_mul(y)?))
    }

    /// The midpoint of `a` and `b`: `Some(None)` if it is not a whole number, `None` if `a + b`
    /// overflows `i64` (part two works with `2 × midpoint = a + b` and gives `None` there too).
    #[inline(always)]
    fn midpoint((ax, ay): Point, (bx, by): Point) -> Option<Option<Point>> {
        let (sx, sy) = (ax.checked_add(bx)?, ay.checked_add(by)?);
        Some((sx % 2 == 0 && sy % 2 == 0).then_some((sx / 2, sy / 2)))
    }

    /// `(text up to the first space, text after it)`; the whole text if there is no space.
    fn split_word(text: &str) -> (&str, &str) {
        match text.bytes().position(|b| b == b' ') {
            Some(i) => (&text[..i], &text[i + 1..]),
            None => (text, ""),
        }
    }

    /// A whole number with an optional `+` or `-` sign at the start of `bytes`, and the rest.
    fn parse_number(bytes: &[u8]) -> Option<(i64, &[u8])> {
        let (negative, digits) = match bytes.first() {
            Some(b'-') => (true, &bytes[1..]),
            Some(b'+') => (false, &bytes[1..]),
            _ => (false, bytes),
        };
        let len = digits.iter().take_while(|b| b.is_ascii_digit()).count();
        if len == 0 || len > 18 {
            return None; // no digits, or a number that might not fit into `i64`
        }
        let value = digits[..len]
            .iter()
            .fold(0i64, |acc, &d| acc * 10 + i64::from(d - b'0'));
        Some((if negative { -value } else { value }, &digits[len..]))
    }

    /// `x,y` (signs optional) that makes up the whole of `text`.
    fn parse_point(text: &str) -> Option<Point> {
        let (x, rest) = parse_number(text.as_bytes())?;
        let (y, rest) = parse_number(rest.strip_prefix(b",")?)?;
        rest.is_empty().then_some((x, y))
    }

    /// A name cut at the first space by [`split_word`]: it only has to be non-empty.
    fn word(text: &str) -> Option<&str> {
        (!text.is_empty()).then_some(text)
    }

    /// The last name of a line, the rest after `and ` or `from `: non-empty and no spaces.
    fn last_name(text: &str) -> Option<&str> {
        word(text).filter(|text| !text.contains(' '))
    }

    /// One line as `(name, rule)`, read by words instead of substring searches
    /// (`split_once(" is ")` has to look for a 4-byte pattern); `None` if it is malformed. Names
    /// have no spaces and numbers no spaces around them.
    fn parse_line_fast(line: &str) -> Option<(&str, Rule<'_>)> {
        let (target, rest) = split_word(line);
        let (kind, rest) = split_word(rest.strip_prefix("is ")?);
        let rule = match kind {
            "at" => Rule::At(parse_point(rest)?),
            "between" => {
                let (a, rest) = split_word(rest);
                Rule::Between(word(a)?, last_name(rest.strip_prefix("and ")?)?)
            }
            delta => Rule::Offset(parse_point(delta)?, last_name(rest.strip_prefix("from ")?)?),
        };
        Some((word(target)?, rule))
    }

    /// A name of up to 8 bytes packed into one `u64` (zero-padded; names have no zero bytes, so
    /// different names give different keys). Hashing and comparing it is one operation each.
    fn short_key(name: &str) -> Option<u64> {
        let bytes = name.as_bytes();
        let mut key = [0; 8];
        key.get_mut(..bytes.len())?.copy_from_slice(bytes);
        Some(u64::from_le_bytes(key))
    }

    /// A rule whose names were replaced by dense IDs (indices into [`Rules::names`]).
    #[derive(Debug, Clone, Copy, PartialEq, Eq)]
    pub enum Op {
        At(Point),
        Offset(Point, u32),
        Between([u32; 2]),
    }

    impl Op {
        /// The IDs the rule reads (`between X and X` lists X twice).
        fn inputs(&self) -> &[u32] {
            match self {
                Op::At(_) => &[],
                Op::Offset(_, base) => std::slice::from_ref(base),
                Op::Between(pair) => pair,
            }
        }
    }

    /// The input with every name interned: each distinct name gets the next free ID once, at parse
    /// time, so the resolver works with plain `Vec` indexing instead of hashing strings.
    pub struct Rules<'a> {
        /// ID -> name.
        pub names: Vec<&'a str>,
        /// `(target ID, rule)` in input order.
        pub rules: Vec<(u32, Op)>,
        /// Name -> ID: names of up to 8 bytes by their [`short_key`], longer ones by the string.
        short_ids: FxHashMap<u64, u32>,
        long_ids: FxHashMap<&'a str, u32>,
    }

    impl<'a> Rules<'a> {
        /// All non-blank lines, read word by word with [`parse_line_fast`] (`None` on a malformed
        /// line). Names of up to 8 bytes are interned by their [`short_key`], longer
        /// ones by the string.
        pub fn parse(input: &'a str) -> Option<Self> {
            // Reserve up front instead of regrowing: one rule per line, and (a guess) at most 1.5
            // distinct names per line.
            let line_count = input.bytes().filter(|&b| b == b'\n').count() + 1;
            let name_count = line_count + line_count / 2;
            let mut short_ids = FxHashMap::with_capacity_and_hasher(name_count, Default::default());
            let mut names = Vec::with_capacity(name_count);
            let mut rules = Vec::with_capacity(line_count);
            let mut long_ids: FxHashMap<&str, u32> = FxHashMap::default();
            let mut intern = |name: &'a str| {
                let next_id = || {
                    names.push(name);
                    names.len() as u32 - 1
                };
                match short_key(name) {
                    Some(key) => *short_ids.entry(key).or_insert_with(next_id),
                    None => *long_ids.entry(name).or_insert_with(next_id),
                }
            };
            for line in lines(input) {
                let (name, rule) = parse_line_fast(line)?;
                let op = match rule {
                    Rule::At(point) => Op::At(point),
                    Rule::Offset(delta, base) => Op::Offset(delta, intern(base)),
                    Rule::Between(a, b) => Op::Between([intern(a), intern(b)]),
                };
                rules.push((intern(name), op));
            }
            Some(Self {
                names,
                rules,
                short_ids,
                long_ids,
            })
        }

        /// The ID of `name`, if the input mentions it.
        fn id(&self, name: &str) -> Option<u32> {
            match short_key(name) {
                Some(key) => self.short_ids.get(&key).copied(),
                None => self.long_ids.get(name).copied(),
            }
        }
    }

    /// The location a rule gives, by plain indexing: `None` on `i64` overflow, `Some(None)` if an
    /// input is not known (yet) or a midpoint is not a whole number.
    #[inline(always)]
    fn evaluate_op(op: Op, known: &[Option<Point>]) -> Option<Option<Point>> {
        Some(match op {
            Op::At(point) => Some(point),
            Op::Offset(delta, base) => match known[base as usize] {
                Some(point) => Some(add(point, delta)?),
                None => None,
            },
            Op::Between([a, b]) => match (known[a as usize], known[b as usize]) {
                (Some(a), Some(b)) => midpoint(a, b)?,
                _ => None,
            },
        })
    }

    /// Dependency-driven propagation (worklist): each rule counts its inputs that are still
    /// unknown. When a name becomes known, only the rules that read it are touched; a rule whose
    /// counter hits zero is evaluated exactly once, with final values (a name never changes once
    /// known). That one evaluation also is the conflict check, so it also runs when the rule's
    /// target is already known. O(rules + references) instead of O(passes × rules).
    pub fn resolve(rules: &Rules) -> Option<Vec<Option<Point>>> {
        let n = rules.names.len();
        // Dependents in CSR form (compressed sparse rows): the rules reading name `i` are
        // `users[start[i]..start[i + 1]]`. Two flat vectors instead of a `Vec<Vec<_>>`.
        // A rule `between X and X` is listed twice for X and its counter starts at 2.
        let mut start = vec![0u32; n + 1];
        let mut waiting = Vec::with_capacity(rules.rules.len());
        for (_, op) in &rules.rules {
            for &input in op.inputs() {
                start[input as usize + 1] += 1;
            }
            waiting.push(op.inputs().len() as u8);
        }
        for i in 0..n {
            start[i + 1] += start[i];
        }
        let mut fill = start.clone();
        let mut users = vec![0u32; start[n] as usize];
        for (r, (_, op)) in rules.rules.iter().enumerate() {
            for &input in op.inputs() {
                users[fill[input as usize] as usize] = r as u32;
                fill[input as usize] += 1;
            }
        }

        let mut known: Vec<Option<Point>> = vec![None; n];
        // Names that became known but whose dependents were not visited yet.
        let mut stack: Vec<u32> = Vec::new();
        // Evaluates a rule whose inputs are all known; `false` on a conflict or `i64` overflow.
        let fire = |r: usize, known: &mut [Option<Point>], stack: &mut Vec<u32>| {
            let (name, op) = rules.rules[r];
            let Some(point) = evaluate_op(op, known) else {
                return false; // overflow
            };
            match (point, known[name as usize]) {
                (None, _) => true, // a midpoint that is not a whole number
                (Some(point), None) => {
                    known[name as usize] = Some(point);
                    stack.push(name);
                    true
                }
                (Some(point), Some(old)) => point == old,
            }
        };
        for (r, &count) in waiting.iter().enumerate() {
            if count == 0 && !fire(r, &mut known, &mut stack) {
                return None;
            }
        }
        while let Some(name) = stack.pop() {
            let (from, to) = (start[name as usize], start[name as usize + 1]);
            for &r in &users[from as usize..to as usize] {
                waiting[r as usize] -= 1;
                if waiting[r as usize] == 0 && !fire(r as usize, &mut known, &mut stack) {
                    return None;
                }
            }
        }
        Some(known)
    }

    pub fn part_one_best(input: &str) -> Option<String> {
        let rules = Rules::parse(input)?;
        let shovel = rules.id("SHOVEL")?;
        let (x, y) = resolve(&rules)?[shovel as usize]?;
        Some(format!("{x},{y}"))
    }

    // ---------------------------------------------------------------------------------------------
    // Part two: the location of `X`. `X` has no rule of its own; it only appears as an input of
    // other rules, so it can only be found by reading rules backwards and combining them. Every
    // rule is a linear equation, so we solve the whole system exactly (Gaussian elimination).
    // ---------------------------------------------------------------------------------------------

    /// An exact fraction in lowest terms (`num-rational`). Part two needs exact halves: a point
    /// between two others may lie on a half-integer coordinate. Every operation goes through the
    /// `Checked*` traits: `None` on `i64` overflow or division by zero.
    pub type Ratio = num_rational::Ratio<i64>;

    /// A whole number as a [`Ratio`].
    const fn int(n: i64) -> Ratio {
        Ratio::new_raw(n, 1)
    }

    const ZERO: Ratio = int(0);

    /// The value as a whole number, `None` if it has a fractional part.
    fn to_int(r: Ratio) -> Option<i64> {
        r.is_integer().then(|| r.to_integer())
    }

    /// An exact location `[x, y]`. Both coordinates obey the same equations, so every row of the
    /// linear system has one set of coefficients and two right-hand sides.
    pub type Exact = [Ratio; 2];

    /// A whole-number point as an [`Exact`] location.
    fn exact((x, y): Point) -> Exact {
        [int(x), int(y)]
    }

    /// `a - factor × b` for both coordinates.
    fn sub_scaled(a: Exact, b: Exact, factor: Ratio) -> Option<Exact> {
        Some([
            a[0].checked_sub(&factor.checked_mul(&b[0])?)?,
            a[1].checked_sub(&factor.checked_mul(&b[1])?)?,
        ])
    }

    /// `"x,y"` if both coordinates are whole numbers.
    fn format_exact([x, y]: Exact) -> Option<String> {
        Some(format!("{},{}", to_int(x)?, to_int(y)?))
    }

    /// A sparse equation row: `(variable ID, coefficient)` sorted by ID, no zero coefficients.
    type Row = Vec<(u32, Ratio)>;

    /// A row from integer terms, which may repeat a variable.
    fn make_row(terms: &mut [(u32, i64)]) -> Row {
        terms.sort_unstable_by_key(|&(var, _)| var);
        let mut row: Row = Vec::with_capacity(terms.len());
        for &(var, c) in terms.iter() {
            match row.last_mut() {
                // Sums of at most three small coefficients: no overflow possible.
                Some((last, sum)) if *last == var => *sum = int(sum.numer() + c),
                _ => row.push((var, int(c))),
            }
        }
        row.retain(|(_, c)| !c.is_zero());
        row
    }

    /// `out = a - factor × b` for two sorted rows, merged in one pass. `out` is a reused buffer,
    /// so the elimination loops don't allocate a new row for every step.
    fn row_sub(a: &[(u32, Ratio)], b: &[(u32, Ratio)], factor: Ratio, out: &mut Row) -> Option<()> {
        out.clear();
        let (mut i, mut j) = (0, 0);
        while i < a.len() || j < b.len() {
            let (var, value) = match (a.get(i), b.get(j)) {
                (Some(&(va, ca)), Some(&(vb, _))) if va < vb => {
                    i += 1;
                    (va, ca)
                }
                (Some(&(va, ca)), Some(&(vb, cb))) if va == vb => {
                    (i, j) = (i + 1, j + 1);
                    (va, ca.checked_sub(&factor.checked_mul(&cb)?)?)
                }
                (_, Some(&(vb, cb))) => {
                    j += 1;
                    (vb, ZERO.checked_sub(&factor.checked_mul(&cb)?)?)
                }
                (Some(&(va, ca)), None) => {
                    i += 1;
                    (va, ca)
                }
                (None, None) => unreachable!(),
            };
            if !value.is_zero() {
                out.push((var, value));
            }
        }
        Some(())
    }

    /// Gaussian elimination on sparse rows over variable IDs (`Vec` indexing instead of hashing).
    /// Only *forward* elimination while adding equations: a new row is reduced by the pivot rows
    /// so far, which never touches the older rows. Every pivot row then contains only variables
    /// that were not pivots when it was added; [`Eliminator::solve`] substitutes backwards once.
    struct Eliminator {
        /// Variable ID → index of its pivot row.
        pivot_of: Vec<Option<u32>>,
        /// `(pivot variable, row with coefficient 1 at the pivot, right-hand side)`.
        rows: Vec<(u32, Row, Exact)>,
        /// Buffer for [`row_sub`].
        scratch: Row,
    }

    impl Eliminator {
        fn new(variables: usize) -> Self {
            Self {
                pivot_of: vec![None; variables],
                rows: Vec::new(),
                scratch: Row::new(),
            }
        }

        /// Subtracts pivot rows from `row` (and `rhs`) until it has no pivot variable left except
        /// `keep` (its own pivot during back substitution). A pivot row only refers to pivots added
        /// after it, so this terminates. `None` on overflow.
        fn reduce(&mut self, row: &mut Row, rhs: &mut Exact, keep: Option<u32>) -> Option<()> {
            while let Some(&(var, factor)) = row
                .iter()
                .find(|&&(v, _)| Some(v) != keep && self.pivot_of[v as usize].is_some())
            {
                let (_, pivot_row, pivot_rhs) = &self.rows[self.pivot_of[var as usize]? as usize];
                row_sub(row, pivot_row, factor, &mut self.scratch)?;
                std::mem::swap(row, &mut self.scratch);
                *rhs = sub_scaled(*rhs, *pivot_rhs, factor)?;
            }
            Some(())
        }

        /// Adds the equation `row · locations = rhs`. `None` on a contradiction or overflow.
        fn add(&mut self, mut row: Row, mut rhs: Exact) -> Option<()> {
            self.reduce(&mut row, &mut rhs, None)?;
            let Some(&(var, scale)) = row.first() else {
                // `0 = rhs`: redundant if `rhs` is zero, a contradiction otherwise.
                return rhs.iter().all(|c| c.is_zero()).then_some(());
            };
            for (_, c) in &mut row {
                *c = c.checked_div(&scale)?;
            }
            rhs = [rhs[0].checked_div(&scale)?, rhs[1].checked_div(&scale)?];
            self.pivot_of[var as usize] = Some(self.rows.len() as u32);
            self.rows.push((var, row, rhs));
            Some(())
        }

        /// Back substitution, newest row first: row `i` only refers to pivots of newer rows, which
        /// are already reduced to free variables. Afterwards a pivot is determined exactly when its
        /// row has no free variable left. Location of every variable (`None` = not determined).
        fn solve(mut self) -> Option<Vec<Option<Exact>>> {
            for i in (0..self.rows.len()).rev() {
                let (pivot, mut row, mut rhs) = std::mem::take(&mut self.rows[i]);
                self.reduce(&mut row, &mut rhs, Some(pivot))?;
                self.rows[i] = (pivot, row, rhs);
            }
            let mut values = vec![None; self.pivot_of.len()];
            for (pivot, row, rhs) in self.rows {
                if row.len() == 1 {
                    values[pivot as usize] = Some(rhs);
                }
            }
            Some(values)
        }
    }

    /// Weighted union-find for `at` and `from` rules, which only ever fix *differences*:
    /// `location(v) = location(root(v)) + offset(v)`, with whole numbers only. A group (one root)
    /// whose root has an `anchor` has known absolute locations.
    struct Groups {
        parent: Vec<u32>,
        /// `location(v) - location(parent(v))`.
        offset: Vec<Point>,
        size: Vec<u32>,
        /// Location of a root, if an `at` rule fixed its group.
        anchor: Vec<Option<Point>>,
    }

    impl Groups {
        fn new(n: usize) -> Self {
            Self {
                parent: (0..n as u32).collect(),
                offset: vec![(0, 0); n],
                size: vec![1; n],
                anchor: vec![None; n],
            }
        }

        /// `(root, location(v) - location(root))`, compressing the path. Union by size keeps the
        /// trees O(log n) deep, so the recursion stays shallow. `None` on overflow.
        fn find(&mut self, v: u32) -> Option<(u32, Point)> {
            let parent = self.parent[v as usize];
            if parent == v {
                return Some((v, (0, 0)));
            }
            let (root, to_root) = self.find(parent)?;
            let offset = add(self.offset[v as usize], to_root)?;
            self.parent[v as usize] = root;
            self.offset[v as usize] = offset;
            Some((root, offset))
        }

        /// Records `location(root) = point`; `None` if the group already has another location.
        fn set_anchor(&mut self, root: u32, point: Point) -> Option<()> {
            match self.anchor[root as usize] {
                Some(old) => (old == point).then_some(()),
                None => {
                    self.anchor[root as usize] = Some(point);
                    Some(())
                }
            }
        }

        /// `location(v) = point`.
        fn fix(&mut self, v: u32, point: Point) -> Option<()> {
            let (root, offset) = self.find(v)?;
            self.set_anchor(root, sub(point, offset)?)
        }

        /// `location(v) = location(base) + delta`; `None` on a contradiction.
        fn link(&mut self, v: u32, base: u32, delta: Point) -> Option<()> {
            let (rv, ov) = self.find(v)?;
            let (rb, ob) = self.find(base)?;
            // location(rv) = location(rb) + ob + delta - ov
            let diff = sub(add(ob, delta)?, ov)?;
            if rv == rb {
                return (diff == (0, 0)).then_some(());
            }
            let (child, root, diff) = if self.size[rv as usize] <= self.size[rb as usize] {
                (rv, rb, diff)
            } else {
                (rb, rv, sub((0, 0), diff)?)
            };
            self.parent[child as usize] = root;
            self.offset[child as usize] = diff;
            self.size[root as usize] += self.size[child as usize];
            match self.anchor[child as usize] {
                Some(point) => self.set_anchor(root, sub(point, diff)?),
                None => Some(()),
            }
        }
    }

    /// Final version. 1) `at` and `from` rules go into a weighted union-find ([`Groups`]): pure
    /// integer arithmetic, almost O(1) per rule, no equation rows. 2) Only `between` rules become
    /// equations, over group roots; roots with a known location are constants moved to the
    /// right-hand side. 3) [`Eliminator`] solves that much smaller system. A name's location is
    /// its root's location plus its offset. `None` on a contradiction anywhere or overflow.
    pub fn solve_linear(rules: &Rules) -> Option<Vec<Option<Exact>>> {
        let n = rules.names.len();
        let mut groups = Groups::new(n);
        for &(name, op) in &rules.rules {
            match op {
                Op::At(point) => groups.fix(name, point)?,
                Op::Offset(delta, base) => groups.link(name, base, delta)?,
                Op::Between(..) => {}
            }
        }
        let mut elimination = Eliminator::new(n);
        for &(name, op) in &rules.rules {
            let Op::Between([a, b]) = op else { continue };
            // 2 location(name) - location(a) - location(b) = 0, rewritten for the roots.
            let mut terms = [(0, 0); 3];
            let mut rhs = (0i64, 0i64);
            let mut len = 0;
            for (var, c) in [(name, 2), (a, -1), (b, -1)] {
                let (root, offset) = groups.find(var)?;
                // c × (location(root) + offset): the offset part moves to the right-hand side.
                rhs = sub(rhs, scale(c, offset)?)?;
                match groups.anchor[root as usize] {
                    Some(point) => rhs = sub(rhs, scale(c, point)?)?,
                    None => {
                        terms[len] = (root, c);
                        len += 1;
                    }
                }
            }
            let row = make_row(&mut terms[..len]);
            elimination.add(row, exact(rhs))?;
        }
        let root_values = elimination.solve()?;
        let mut values = Vec::with_capacity(n);
        for v in 0..n as u32 {
            let (root, offset) = groups.find(v)?;
            let root_value = match groups.anchor[root as usize] {
                Some(point) => Some(exact(point)),
                None => root_values[root as usize],
            };
            values.push(match root_value {
                Some([x, y]) => {
                    let [dx, dy] = exact(offset);
                    Some([x.checked_add(&dx)?, y.checked_add(&dy)?])
                }
                None => None,
            });
        }
        Some(values)
    }

    pub fn part_two_best(input: &str) -> Option<String> {
        let rules = Rules::parse(input)?;
        let x = rules.id("X")?;
        format_exact(solve_linear(&rules)?[x as usize]?)
    }

    #[cfg(test)]
    mod tests {
        use super::*;
        use advent_of_code::rng::XorShift;

        /// Both parts' examples: `07.txt` (the puzzle's, no `X`) and our own `07-2.txt`.
        #[test]
        fn test_examples() {
            let day = super::super::DAY;
            let input = advent_of_code::template::read_file("examples", day);
            assert_eq!(part_one_best(&input).as_deref(), Some("10185,13797"));
            assert_eq!(part_two_best(&input), None);
            let input = advent_of_code::template::read_file_part("examples", day, 2);
            assert_eq!(part_one_best(&input).as_deref(), Some("9,5"));
            assert_eq!(part_two_best(&input).as_deref(), Some("10,7"));
        }

        #[test]
        fn test_part_one_propagation() {
            for (input, expected) in [
                // A second, consistent rule for A and a cycle (B <-> C) that can't be resolved.
                (
                    "A is at 2,2\nA is +2,+2 from O\nO is at 0,0\nB is +1,+0 from C\n\
                 C is -1,+0 from B\nSHOVEL is between A and O",
                    Some("1,1"),
                ),
                // Conflicts, also in a name SHOVEL does not depend on.
                ("SHOVEL is at 1,1\nSHOVEL is at 2,2", None),
                (
                    "SHOVEL is at 1,1\nX is at 0,0\nY is +1,+0 from X\nY is at 5,5",
                    None,
                ),
                // Forward propagation: an odd midpoint is unknown, not a conflict (the reference
                // treats it as an equation and gives `None` here).
                (
                    "SHOVEL is between A and B\nA is at 0,0\nB is at 1,0\nSHOVEL is at 7,7",
                    Some("7,7"),
                ),
                ("A is at 1,1", None), // no SHOVEL
            ] {
                assert_eq!(part_one_best(input).as_deref(), expected, "{input}");
            }
        }

        #[test]
        fn test_parser_edge_cases() {
            // CRLF, blank lines, surrounding spaces, a leading `+`, `between X and X`, self-reference
            // and a long name.
            let input = "\r\n  LONGLONGNAMEWITHMORETHANEIGHTLETTERS is at +4,-6 \r\n\r\n\
                     X is between LONGLONGNAMEWITHMORETHANEIGHTLETTERS and \
                     LONGLONGNAMEWITHMORETHANEIGHTLETTERS\r\nZ is +1,+1 from Z\r\n\
                     SHOVEL is -0,+1 from X\r\n";
            assert_eq!(part_one_best(input).as_deref(), Some("4,-5"));
            for bad in [
                "SHOVEL at 1,1",
                "SHOVEL is at 1",
                "SHOVEL is near X",
                "S is at a,b",
            ] {
                assert_eq!(part_one_best(bad), None, "{bad}");
                assert_eq!(part_two_best(bad), None, "{bad}");
                assert!(Rules::parse(bad).is_none(), "{bad}");
            }
        }

        #[test]
        fn test_overflow_is_none() {
            // A chain of offsets whose sum exceeds `i64`: `None`, not a panic or a wrapped value,
            // even though the wanted name does not depend on it.
            let mut input = String::from("SHOVEL is at 1,1\nX is at 1,1\nA0 is at 0,0");
            for i in 1..=11 {
                input += &format!("\nA{i} is +900000000000000000,+0 from A{}", i - 1);
            }
            assert_eq!(part_one_best(&input), None);
            assert_eq!(part_two_best(&input), None);
            // Ten links still fit.
            let fits = input.rsplit_once('\n').unwrap().0.to_string();
            assert_eq!(part_one_best(&fits).as_deref(), Some("1,1"));
            assert_eq!(part_two_best(&fits).as_deref(), Some("1,1"));
            // A midpoint whose sum overflows: `None` in both parts.
            let input = fits.replace(
                "SHOVEL is at 1,1\nX is at 1,1",
                "SHOVEL is between A10 and B",
            ) + "\nB is +2,+0 from A10\nX is +0,+0 from SHOVEL";
            assert_eq!(part_one_best(&input), None);
            assert_eq!(part_two_best(&input), None);
            let small = "A is at 900000000000000000,0\nB is +2,+0 from A\n\
                     SHOVEL is between A and B\nX is +0,+0 from SHOVEL";
            assert_eq!(
                part_one_best(small).as_deref(),
                Some("900000000000000001,0")
            );
            assert_eq!(
                part_two_best(small).as_deref(),
                Some("900000000000000001,0")
            );
        }

        #[test]
        fn test_part_two_backwards_and_elimination() {
            for (input, expected) in [
                // Only backwards: X = 2Y - Z.
                (
                    "Y is at 4,6\nY is between X and Z\nZ is at 2,2",
                    Some("6,10"),
                ),
                // Backwards through an offset: X = Y - delta.
                ("Y is at 4,6\nY is +1,-1 from X", Some("3,7")),
                // Needs elimination: A = (B + C) / 2 and B = (A + D) / 2 give 3A = D + 2C.
                (
                    "A is between B and C\nB is between A and D\nC is at 0,0\nD is at 6,3\n\
                 X is +1,+1 from A",
                    Some("3,2"),
                ),
                // A half-integer intermediate point (M = 0.5,0.5) and a whole-number X.
                (
                    "A is at 0,0\nB is at 1,1\nM is between A and B\nM is between X and C\n\
                 C is at 0,0",
                    Some("1,1"),
                ),
                // Not determined, not a whole number, contradictions (also by elimination only, and
                // a line referring to itself with a non-zero offset).
                ("X is +1,+0 from Y", None),
                ("X is between A and B\nA is at 0,0\nB is at 1,0", None),
                ("X is at 1,1\nY is at 0,0\nY is at 0,1", None),
                (
                    "X is at 7,7\nX is between A and B\nA is at 0,0\nB is at 1,0",
                    None,
                ),
                (
                    "W is between C and X\nW is between C and T\nT is at 1,1\nX is at 2,2",
                    None,
                ),
                ("X is at 1,1\nZ is +1,+1 from Z", None),
            ] {
                assert_eq!(part_two_best(input).as_deref(), expected, "{input}");
            }
        }

        /// A name made of capital letters only (the reference's contract): `prefix` + `i` in base 26.
        fn name(prefix: &str, mut i: usize) -> String {
            let mut letters = Vec::new();
            loop {
                letters.push(b'A' + (i % 26) as u8);
                i /= 26;
                if i == 0 {
                    break;
                }
            }
            letters.reverse();
            format!("{prefix}{}", String::from_utf8(letters).unwrap())
        }

        /// A random input built from a hidden true location of every name, so alternative rules
        /// agree. Some names are only referenced, a cycle hangs off an undefined name, and sometimes
        /// a wrong location makes the input contradictory.
        fn random_part_one_input(rng: &mut XorShift) -> String {
            let count = 3 + rng.below(30);
            let names: Vec<String> = (0..count)
                .map(|i| {
                    if i == 0 {
                        "SHOVEL".into()
                    } else {
                        name("N", i)
                    }
                })
                .collect();
            let truth: Vec<Point> = (0..count)
                .map(|_| (rng.below(41) as i64 - 20, rng.below(41) as i64 - 20))
                .collect();
            let undefined = rng.below(count); // never gets an `at` rule
            let mut lines = Vec::new();
            for _ in 0..count * 2 {
                let target = rng.below(count);
                let (x, y) = truth[target];
                let other = rng.below(count);
                let (ox, oy) = truth[other];
                let line = match rng.below(10) {
                    0..=2 if target != undefined => format!("{} is at {x},{y}", names[target]),
                    0..=5 => format!(
                        "{} is {:+},{:+} from {}",
                        names[target],
                        x - ox,
                        y - oy,
                        names[other]
                    ),
                    _ => {
                        // Mirror `other` through the target, so the midpoint is the target.
                        let mirror = name("M", lines.len());
                        let (mx, my) = (2 * x - ox, 2 * y - oy);
                        lines.push(format!("{mirror} is at {mx},{my}"));
                        format!("{} is between {} and {mirror}", names[target], names[other])
                    }
                };
                lines.push(line);
            }
            lines.push("CYCLEA is +1,+0 from CYCLEB".into());
            lines.push("CYCLEB is between CYCLEA and NOWHERE".into());
            if rng.below(4) == 0 {
                let target = rng.below(count);
                lines.push(format!("{} is at 999,999", names[target]));
            }
            rng.shuffle(&mut lines);
            lines.join("\n")
        }

        /// Part one: forward propagation answers fewer inputs than the reference's linear system
        /// (an odd midpoint is "unknown" there, a name found only backwards stays unknown), but where
        /// both give an answer it must be the same.
        #[test]
        fn test_part_one_best_matches_reference_where_both_answer() {
            let mut rng = XorShift(0x9E37_79B9_7F4A_7C15);
            let (mut both, mut none) = (0, 0);
            for _ in 0..2000 {
                let input = random_part_one_input(&mut rng);
                let (best, naive) = (part_one_best(&input), super::super::part_one_naive(&input));
                match (&best, &naive) {
                    (Some(_), Some(_)) => {
                        assert_eq!(best, naive, "{input}");
                        both += 1;
                    }
                    (None, None) => none += 1,
                    _ => {}
                }
            }
            assert!(both > 300 && none > 100, "both = {both}, none = {none}");
        }

        /// A random linear system built from a hidden true location of every name: alternative
        /// rules agree, some names are hidden (only reachable backwards or by elimination), some are
        /// unrelated, and sometimes a wrong rule makes the whole input contradictory.
        fn random_part_two_input(rng: &mut XorShift) -> String {
            let count = 2 + rng.below(12);
            let mut names: Vec<String> = vec!["X".into()];
            names.extend((1..count).map(|i| name("N", i)));
            let mut truth: Vec<Point> = (0..count)
                .map(|_| (rng.below(21) as i64 - 10, rng.below(21) as i64 - 10))
                .collect();
            let mut lines = Vec::new();
            for _ in 0..count + rng.below(count + 1) {
                let target = rng.below(names.len());
                let (x, y) = truth[target];
                let other = rng.below(names.len());
                let (ox, oy) = truth[other];
                let line = match rng.below(10) {
                    // Never `at` for X itself, otherwise the answer is trivial.
                    0..=1 if target != 0 => format!("{} is at {x},{y}", names[target]),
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
                            format!(
                                "{} is between {} and {}",
                                names[target], names[other], names[third]
                            )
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
            rng.shuffle(&mut lines);
            lines.join("\n")
        }

        /// Part two solves the same linear system as the reference: the answers must be equal on
        /// every generated input, found or `None`.
        #[test]
        fn test_part_two_best_matches_naive_on_generated_inputs() {
            let mut rng = XorShift(0x2545_F491_4F6C_DD1D);
            let (mut some, mut none) = (0, 0);
            for _ in 0..3000 {
                let input = random_part_two_input(&mut rng);
                let best = part_two_best(&input);
                assert_eq!(best, super::super::part_two_naive(&input), "{input}");
                match best {
                    Some(_) => some += 1,
                    None => none += 1,
                }
            }
            assert!(some > 300 && none > 300, "some = {some}, none = {none}");
        }
    }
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
