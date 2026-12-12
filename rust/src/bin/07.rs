//! Day 7: Lava Flows. Algorithm, optimisations and measurements: `docs/day07.md`.

use advent_of_code::fx::FxHashMap;
use std::collections::HashMap;

advent_of_code::solution!(7);

/// A location `(x, y)`.
type Point = (i64, i64);

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Rule<'a> {
    At(Point),
    Offset(Point, &'a str),
    Between(&'a str, &'a str),
}

fn parse_pair(text: &str) -> Option<Point> {
    let (x, y) = text.split_once(',')?;
    // `i64::from_str` accepts a leading `+` as well as `-`.
    Some((x.trim().parse().ok()?, y.trim().parse().ok()?))
}

/// One line as `(name, rule)`; `None` if it is malformed.
fn parse_line(line: &str) -> Option<(&str, Rule<'_>)> {
    let (name, rest) = line.split_once(" is ")?;
    let rule = if let Some(coords) = rest.strip_prefix("at ") {
        Rule::At(parse_pair(coords)?)
    } else if let Some(pair) = rest.strip_prefix("between ") {
        let (a, b) = pair.split_once(" and ")?;
        Rule::Between(a, b)
    } else {
        let (delta, base) = rest.split_once(" from ")?;
        Rule::Offset(parse_pair(delta)?, base)
    };
    Some((name, rule))
}

/// The non-empty, trimmed lines of the input.
fn lines(input: &str) -> impl Iterator<Item = &str> {
    input.lines().map(str::trim).filter(|l| !l.is_empty())
}

/// All rules as `(name, rule)`. A name may have several rules (the real input repeats 192 of
/// its 590 names with alternative descriptions of the same location).
pub fn parse_rules(input: &str) -> Option<Vec<(&str, Rule<'_>)>> {
    lines(input).map(parse_line).collect()
}

/// The location a rule gives: `Some(Some(point))`, or `Some(None)` if something it refers to is
/// unknown or a midpoint is not a whole number. `None` if a coordinate overflows `i64`, which
/// makes the whole answer `None` (as in part two).
#[inline(always)]
fn evaluate(rule: &Rule, known: &HashMap<&str, Point>) -> Option<Option<Point>> {
    Some(match rule {
        Rule::At(point) => Some(*point),
        Rule::Offset(delta, base) => match known.get(base) {
            Some(&point) => Some(add(point, *delta)?),
            None => None,
        },
        Rule::Between(a, b) => match (known.get(a), known.get(b)) {
            (Some(&a), Some(&b)) => midpoint(a, b)?,
            _ => None,
        },
    })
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

/// Forward propagation to a fixed point: repeatedly apply every rule whose inputs are known,
/// until a pass learns nothing new. Order of the lines and cycles don't matter. `None` if two
/// rules give one name different locations, or a coordinate overflows `i64`. The real input
/// needs 13 passes (12 that learn something and a final one that confirms nothing changes).
pub fn resolve_all<'a>(rules: &[(&'a str, Rule<'a>)]) -> Option<HashMap<&'a str, Point>> {
    let mut known: HashMap<&str, Point> = HashMap::new();
    let mut changed = true;
    while changed {
        changed = false;
        for (name, rule) in rules {
            if known.contains_key(name) {
                continue;
            }
            if let Some(point) = evaluate(rule, &known)? {
                known.insert(name, point);
                changed = true;
            }
        }
    }
    for (name, rule) in rules {
        if evaluate(rule, &known)?.is_some_and(|point| known[name] != point) {
            return None;
        }
    }
    Some(known)
}

/// The first, straightforward version: kept as the reference for tests and the benchmark.
pub fn part_one_naive(input: &str) -> Option<String> {
    let rules = parse_rules(input)?;
    let (x, y) = *resolve_all(&rules)?.get("SHOVEL")?;
    Some(format!("{x},{y}"))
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

/// [`parse_line`] by words instead of substring searches (`split_once(" is ")` has to look for
/// a 4-byte pattern). Stricter: names have no spaces and numbers no spaces around them.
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
    /// The grammar of [`parse_rules`] (`None` on a malformed line), read word by word with
    /// [`parse_line_fast`]. Names of up to 8 bytes are interned by their [`short_key`], longer
    /// ones by the string.
    pub fn parse(input: &'a str) -> Option<Self> {
        // Reserve up front instead of regrowing: one rule per line, and (a guess) at most 1.5
        // distinct names per line (590 defined + 301 only referenced on 790 lines here).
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

/// [`evaluate`] with IDs: a plain index instead of a hash lookup. The same result: `None` on
/// `i64` overflow, `Some(None)` if the location is not known (yet).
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

/// Intermediate step: the same fixed-point loop as [`resolve_all`], but on interned IDs.
/// Location of every ID (`None` = unknown), or `None` on conflicting rules or `i64` overflow.
pub fn resolve_passes(rules: &Rules) -> Option<Vec<Option<Point>>> {
    let mut known = vec![None; rules.names.len()];
    let mut changed = true;
    while changed {
        changed = false;
        for &(name, op) in &rules.rules {
            if known[name as usize].is_some() {
                continue;
            }
            if let Some(point) = evaluate_op(op, &known)? {
                known[name as usize] = Some(point);
                changed = true;
            }
        }
    }
    for &(name, op) in &rules.rules {
        if evaluate_op(op, &known)?.is_some_and(|point| known[name as usize] != Some(point)) {
            return None;
        }
    }
    Some(known)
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

pub fn part_one(input: &str) -> Option<String> {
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

/// Greatest common divisor (Euclid).
fn gcd(mut a: u64, mut b: u64) -> u64 {
    while b != 0 {
        (a, b) = (b, a % b);
    }
    a
}

/// [`gcd`] in 128 bits (a library call per division, so only for values beyond `u64`).
fn gcd_u128(mut a: u128, mut b: u128) -> u128 {
    while b != 0 {
        (a, b) = (b, a % b);
    }
    a
}

/// An exact fraction `num / den` in lowest terms with `den > 0`. Part two needs exact halves
/// (a point between two others may lie on a half-integer coordinate) and there is no
/// rational-number crate in `Cargo.toml`. Every operation is checked: `None` on `i64` overflow.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Ratio {
    num: i64,
    den: i64,
}

impl Ratio {
    const ZERO: Self = Self { num: 0, den: 1 };
    pub const ONE: Self = Self { num: 1, den: 1 }; // pub: used by the tests only

    const fn int(num: i64) -> Self {
        Self { num, den: 1 }
    }

    /// Reduces `num / den` (computed in `i128`, so products of two `i64` can't overflow).
    fn reduce(num: i128, den: i128) -> Option<Self> {
        // Fast path: most values in the real input are whole numbers.
        if den == 1 {
            return Some(Self::int(i64::try_from(num).ok()?));
        }
        let (num, den) = match den {
            0 => return None,
            ..0 => (num.checked_neg()?, -den),
            _ => (num, den),
        };
        // 64-bit division is one instruction; 128-bit division is a library call.
        if let (Ok(num), Ok(den)) = (i64::try_from(num), i64::try_from(den)) {
            let g = gcd(num.unsigned_abs(), den.unsigned_abs()) as i64; // in 1..=den
            return Some(Self {
                num: num / g,
                den: den / g,
            });
        }
        let g = gcd_u128(num.unsigned_abs(), den.unsigned_abs()) as i128; // >= 1: `den != 0`
        Some(Self {
            num: i64::try_from(num / g).ok()?,
            den: i64::try_from(den / g).ok()?,
        })
    }

    fn checked_add(self, o: Self) -> Option<Self> {
        let (a, b, c, d) = (
            self.num as i128,
            self.den as i128,
            o.num as i128,
            o.den as i128,
        );
        Self::reduce((a * d).checked_add(c * b)?, b * d)
    }

    fn checked_sub(self, o: Self) -> Option<Self> {
        let (a, b, c, d) = (
            self.num as i128,
            self.den as i128,
            o.num as i128,
            o.den as i128,
        );
        Self::reduce((a * d).checked_sub(c * b)?, b * d)
    }

    fn checked_mul(self, o: Self) -> Option<Self> {
        Self::reduce(
            self.num as i128 * o.num as i128,
            self.den as i128 * o.den as i128,
        )
    }

    /// `None` also when dividing by zero.
    fn checked_div(self, o: Self) -> Option<Self> {
        Self::reduce(
            self.num as i128 * o.den as i128,
            self.den as i128 * o.num as i128,
        )
    }

    fn is_zero(self) -> bool {
        self.num == 0
    }

    /// The value as a whole number, `None` if it has a fractional part.
    fn to_int(self) -> Option<i64> {
        (self.den == 1).then_some(self.num)
    }
}

/// Zero, so that `std::mem::take` works on rows that contain an [`Exact`].
impl Default for Ratio {
    fn default() -> Self {
        Self::ZERO
    }
}

/// An exact location `[x, y]`. Both coordinates obey the same equations, so every row of the
/// linear system has one set of coefficients and two right-hand sides.
pub type Exact = [Ratio; 2];

/// A whole-number point as an [`Exact`] location.
fn exact((x, y): Point) -> Exact {
    [Ratio::int(x), Ratio::int(y)]
}

/// `a - factor × b` for both coordinates.
fn sub_scaled(a: Exact, b: Exact, factor: Ratio) -> Option<Exact> {
    Some([
        a[0].checked_sub(factor.checked_mul(b[0])?)?,
        a[1].checked_sub(factor.checked_mul(b[1])?)?,
    ])
}

/// `"x,y"` if both coordinates are whole numbers.
fn format_exact([x, y]: Exact) -> Option<String> {
    Some(format!("{},{}", x.to_int()?, y.to_int()?))
}

/// One equation of the naive solver: `Σ coefficient × location(name) = rhs`.
type NaiveRow<'a> = (HashMap<&'a str, Ratio>, Exact);

/// A rule as an equation: `at p` → `n = p`; `d from b` → `n - b = d`; `between a and b` →
/// `2n - a - b = 0`. Repeated names (`between A and A`, `from` itself) are added up.
fn naive_equation<'a>(name: &'a str, rule: &Rule<'a>) -> Option<NaiveRow<'a>> {
    let (terms, rhs): (&[(&str, i64)], Point) = match rule {
        Rule::At(point) => (&[(name, 1)], *point),
        Rule::Offset(delta, base) => (&[(name, 1), (base, -1)], *delta),
        Rule::Between(a, b) => (&[(name, 2), (a, -1), (b, -1)], (0, 0)),
    };
    let mut row: HashMap<&str, Ratio> = HashMap::new();
    for &(var, coefficient) in terms {
        let sum = row.get(var).copied().unwrap_or(Ratio::ZERO);
        row.insert(var, sum.checked_add(Ratio::int(coefficient))?);
    }
    row.retain(|_, c| !c.is_zero());
    Some((row, exact(rhs)))
}

/// `row -= factor × other` (coefficients and right-hand side).
fn naive_sub<'a>(row: &mut NaiveRow<'a>, other: &NaiveRow<'a>, factor: Ratio) -> Option<()> {
    for (&var, &c) in &other.0 {
        let value = row
            .0
            .get(var)
            .copied()
            .unwrap_or(Ratio::ZERO)
            .checked_sub(factor.checked_mul(c)?)?;
        if value.is_zero() {
            row.0.remove(var);
        } else {
            row.0.insert(var, value);
        }
    }
    row.1 = sub_scaled(row.1, other.1, factor)?;
    Some(())
}

/// The first, straightforward version of part two: Gauss–Jordan elimination on equations keyed
/// by name strings. Every new equation is reduced by the pivots so far; if it has a variable
/// left, that variable becomes a new pivot and is eliminated from all other pivot rows, so each
/// pivot row only contains its pivot and free variables. A name is determined exactly when its
/// row has no free variables. `None` if the equations contradict each other (`0 = non-zero`,
/// anywhere, as in part one) or a number overflows `i64`.
pub fn solve_linear_naive<'a>(rules: &[(&'a str, Rule<'a>)]) -> Option<HashMap<&'a str, Exact>> {
    let mut pivots: HashMap<&str, NaiveRow> = HashMap::new();
    for (name, rule) in rules {
        let mut row = naive_equation(name, rule)?;
        while let Some(var) = row.0.keys().copied().find(|v| pivots.contains_key(v)) {
            let factor = row.0[var];
            naive_sub(&mut row, &pivots[var], factor)?;
        }
        // The smallest name, so the result does not depend on `HashMap` order.
        let Some(var) = row.0.keys().copied().min() else {
            if row.1.iter().all(|c| c.is_zero()) {
                continue; // follows from the earlier equations
            }
            return None; // contradicts them
        };
        let scale = row.0[var];
        for c in row.0.values_mut() {
            *c = c.checked_div(scale)?;
        }
        row.1 = [row.1[0].checked_div(scale)?, row.1[1].checked_div(scale)?];
        for other in pivots.values_mut() {
            if let Some(&factor) = other.0.get(var) {
                naive_sub(other, &row, factor)?;
            }
        }
        pivots.insert(var, row);
    }
    Some(
        pivots
            .into_iter()
            .filter(|(_, (row, _))| row.len() == 1)
            .map(|(name, (_, rhs))| (name, rhs))
            .collect(),
    )
}

/// The first, straightforward version: kept as the reference for tests and the benchmark.
pub fn part_two_naive(input: &str) -> Option<String> {
    let rules = parse_rules(input)?;
    format_exact(*solve_linear_naive(&rules)?.get("X")?)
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
            Some((last, sum)) if *last == var => *sum = Ratio::int(sum.num + c),
            _ => row.push((var, Ratio::int(c))),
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
                (va, ca.checked_sub(factor.checked_mul(cb)?)?)
            }
            (_, Some(&(vb, cb))) => {
                j += 1;
                (vb, Ratio::ZERO.checked_sub(factor.checked_mul(cb)?)?)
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
            *c = c.checked_div(scale)?;
        }
        rhs = [rhs[0].checked_div(scale)?, rhs[1].checked_div(scale)?];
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

/// Intermediate step: [`solve_linear_naive`]'s equations, but on interned IDs and with the
/// sparse [`Eliminator`]. Every rule (also `at` and `from`) is a row of the system.
pub fn solve_linear_ids(rules: &Rules) -> Option<Vec<Option<Exact>>> {
    let mut elimination = Eliminator::new(rules.names.len());
    for &(name, op) in &rules.rules {
        let (row, rhs) = match op {
            Op::At(point) => (make_row(&mut [(name, 1)]), point),
            Op::Offset(delta, base) => (make_row(&mut [(name, 1), (base, -1)]), delta),
            Op::Between([a, b]) => (make_row(&mut [(name, 2), (a, -1), (b, -1)]), (0, 0)),
        };
        elimination.add(row, exact(rhs))?;
    }
    elimination.solve()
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
                Some([x.checked_add(dx)?, y.checked_add(dy)?])
            }
            None => None,
        });
    }
    Some(values)
}

pub fn part_two(input: &str) -> Option<String> {
    let rules = Rules::parse(input)?;
    let x = rules.id("X")?;
    format_exact(solve_linear(&rules)?[x as usize]?)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_part_one() {
        let input = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(part_one(&input).as_deref(), Some("10185,13797"));
        assert_eq!(part_one_naive(&input).as_deref(), Some("10185,13797"));
    }

    #[test]
    fn test_intermediate_locations() {
        let input = advent_of_code::template::read_file("examples", DAY);
        let known = resolve_all(&parse_rules(&input).unwrap()).unwrap();
        assert_eq!(known["B"], (10623, 13546));
        assert_eq!(known["D"], (10501, 13717));
        assert_eq!(known["C"], (10410, 13777));
        assert!(!known.contains_key("G")); // H is not defined
    }

    #[test]
    fn test_repeated_names_and_cycles() {
        // A second, consistent rule for A and a cycle (B <-> C) that can't be resolved.
        let input = "A is at 2,2\nA is +2,+2 from O\nO is at 0,0\nB is +1,+0 from C\n\
                     C is -1,+0 from B\nSHOVEL is between A and O";
        assert_eq!(part_one(input).as_deref(), Some("1,1"));
        assert_eq!(part_one_naive(input).as_deref(), Some("1,1"));
    }

    #[test]
    fn test_conflicting_rules_are_none() {
        for input in [
            "SHOVEL is at 1,1\nSHOVEL is at 2,2",
            // The conflict is in a name SHOVEL does not depend on: still `None`.
            "SHOVEL is at 1,1\nX is at 0,0\nY is +1,+0 from X\nY is at 5,5",
        ] {
            assert_eq!(part_one(input), None, "{input}");
            assert_eq!(part_one_naive(input), None, "{input}");
        }
    }

    #[test]
    fn test_odd_midpoint_is_unknown_not_conflict() {
        // SHOVEL's first rule has a midpoint of 0.5, so only the second rule gives a location.
        let input = "SHOVEL is between A and B\nA is at 0,0\nB is at 1,0\nSHOVEL is at 7,7";
        assert_eq!(part_one(input).as_deref(), Some("7,7"));
        assert_eq!(part_one_naive(input).as_deref(), Some("7,7"));
    }

    #[test]
    fn test_parser_edge_cases() {
        // CRLF, blank lines, surrounding spaces, a leading `+`, `between X and X`, self-reference
        // and a long name.
        let input = "\r\n  LONGLONGNAMEWITHMORETHANEIGHTLETTERS is at +4,-6 \r\n\r\n\
                     X is between LONGLONGNAMEWITHMORETHANEIGHTLETTERS and \
                     LONGLONGNAMEWITHMORETHANEIGHTLETTERS\r\nZ is +1,+1 from Z\r\n\
                     SHOVEL is -0,+1 from X\r\n";
        assert_eq!(part_one(input).as_deref(), Some("4,-5"));
        assert_eq!(part_one_naive(input).as_deref(), Some("4,-5"));
        for bad in [
            "SHOVEL at 1,1",
            "SHOVEL is at 1",
            "SHOVEL is near X",
            "S is at a,b",
        ] {
            assert_eq!(part_one(bad), None, "{bad}");
            assert!(Rules::parse(bad).is_none(), "{bad}");
        }
        assert_eq!(part_one("A is at 1,1"), None); // no SHOVEL
    }

    #[test]
    fn test_part_one_overflow_is_none() {
        // A chain of offsets whose sum exceeds `i64`: `None` (not a panic, not a wrapped value)
        // in both versions, even though SHOVEL does not depend on it (as in part two).
        let mut input = String::from("SHOVEL is at 1,1\nA0 is at 0,0");
        for i in 1..=11 {
            input += &format!("\nA{i} is +900000000000000000,+0 from A{}", i - 1);
        }
        assert_eq!(part_one(&input), None);
        assert_eq!(part_one_naive(&input), None);
        // Ten links still fit.
        let fits = input.rsplit_once('\n').unwrap().0.to_string();
        assert_eq!(part_one(&fits).as_deref(), Some("1,1"));
        assert_eq!(part_one_naive(&fits).as_deref(), Some("1,1"));
        // A midpoint of two coordinates near `i64::MAX` whose sum overflows: `None` in both
        // parts and all versions (part two computes `2 × SHOVEL = A10 + B`).
        let input = fits.replace("SHOVEL is at 1,1", "SHOVEL is between A10 and B")
            + "\nB is +2,+0 from A10\nX is +0,+0 from SHOVEL";
        assert_eq!(part_one(&input), None);
        assert_eq!(part_one_naive(&input), None);
        assert_eq!(both_part_two(&input), [None, None]);
        // A smaller midpoint of the same shape is fine.
        let small = "A is at 900000000000000000,0\nB is +2,+0 from A\n\
                     SHOVEL is between A and B\nX is +0,+0 from SHOVEL";
        let expected = Some("900000000000000001,0".to_string());
        assert_eq!(part_one(small), expected);
        assert_eq!(part_one_naive(small), expected);
        assert_eq!(both_part_two(small), [expected.clone(), expected]);
    }

    use advent_of_code::rng::XorShift;

    /// A random input built from a hidden true location of every name, so alternative rules
    /// for one name agree. A few rules are made wrong on purpose (conflicts, odd midpoints),
    /// some names are only referenced, never defined, and some rules form cycles.
    fn random_input(rng: &mut XorShift) -> String {
        let count = 3 + rng.below(30);
        let names: Vec<String> = (0..count)
            .map(|i| {
                if i == 0 {
                    "SHOVEL".into()
                } else {
                    format!("N{i}")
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
                    let mirror = format!("M{}", lines.len());
                    let (mx, my) = (2 * x - ox, 2 * y - oy);
                    lines.push(format!("{mirror} is at {mx},{my}"));
                    format!("{} is between {} and {mirror}", names[target], names[other])
                }
            };
            lines.push(line);
        }
        // A cycle of references to a name that is never defined.
        lines.push("CYCLEA is +1,+0 from CYCLEB".into());
        lines.push("CYCLEB is between CYCLEA and NOWHERE".into());
        if rng.below(4) == 0 {
            // A wrong location (conflict) or an odd midpoint.
            let target = rng.below(count);
            lines.push(format!("{} is at 999,999", names[target]));
        }
        if rng.below(4) == 0 {
            let target = rng.below(count);
            lines.push(format!(
                "ODDA is at 0,0\nODDB is at 1,0\n{} is between ODDA and ODDB",
                names[target]
            ));
        }
        rng.shuffle(&mut lines);
        lines.join("\n")
    }

    #[test]
    fn test_optimised_matches_naive_on_random_inputs() {
        let mut rng = XorShift(0x9E37_79B9_7F4A_7C15);
        let (mut some, mut none) = (0, 0);
        for _ in 0..2000 {
            let input = random_input(&mut rng);
            let naive = resolve_all(&parse_rules(&input).unwrap());
            let rules = Rules::parse(&input).unwrap();
            // Compare every name's location, not just SHOVEL's.
            let as_map = |known: Vec<Option<Point>>| -> HashMap<&str, Point> {
                (rules.names.iter().zip(known))
                    .filter_map(|(&name, point)| Some((name, point?)))
                    .collect()
            };
            let passes = resolve_passes(&rules).map(as_map);
            let fast = resolve(&rules).map(as_map);
            assert_eq!(passes, naive, "{input}");
            assert_eq!(fast, naive, "{input}");
            assert_eq!(part_one(&input), part_one_naive(&input), "{input}");
            match naive {
                Some(_) => some += 1,
                None => none += 1,
            }
        }
        // Both outcomes must really occur, otherwise the test proves little.
        assert!(some > 100 && none > 100, "some = {some}, none = {none}");
    }

    /// Both versions of part two.
    fn both_part_two(input: &str) -> [Option<String>; 2] {
        [part_two(input), part_two_naive(input)]
    }

    #[test]
    fn test_part_two() {
        // The puzzle has no example for part two; `07-2.txt` is our own. `X` is never defined:
        // `W` is between `C` and `X` and also between `C` and `T`, so `X` must equal `T`.
        let input = advent_of_code::template::read_file_part("examples", DAY, 2);
        assert_eq!(
            both_part_two(&input),
            [Some("10,7".into()), Some("10,7".into())]
        );
        assert_eq!(part_one(&input).as_deref(), Some("9,5"));
        // The part-one example has no `X`.
        let example = advent_of_code::template::read_file("examples", DAY);
        assert_eq!(both_part_two(&example), [None, None]);
    }

    #[test]
    fn test_part_two_own_example_all_locations() {
        let input = advent_of_code::template::read_file_part("examples", DAY, 2);
        let known = solve_linear_naive(&parse_rules(&input).unwrap()).unwrap();
        // P = (Q + C) / 2 and Q = (P + T) / 2 together give 3P = T + 2C.
        assert_eq!(known["P"], exact((10, 5)));
        assert_eq!(known["Q"], exact((10, 6)));
        // W = (C + T) / 2 lies on a half-integer coordinate; part one can't express that.
        assert_eq!(
            known["W"],
            [
                Ratio::int(10),
                Ratio::int(11).checked_div(Ratio::int(2)).unwrap()
            ]
        );
        assert_eq!(known.len(), 8); // every name, X included
    }

    #[test]
    fn test_part_two_backwards_and_elimination() {
        for (input, expected) in [
            // Only backwards: X = 2Y - Z.
            ("Y is at 4,6\nY is between X and Z\nZ is at 2,2", "6,10"),
            // Backwards through an offset: X = Y - delta.
            ("Y is at 4,6\nY is +1,-1 from X", "3,7"),
            // Needs elimination: A = (B + C) / 2 and B = (A + D) / 2 give 3A = D + 2C.
            (
                "A is between B and C\nB is between A and D\nC is at 0,0\nD is at 6,3\n\
                 X is +1,+1 from A",
                "3,2",
            ),
            // A half-integer intermediate point (M = 0.5,0.5) and a whole-number X.
            (
                "A is at 0,0\nB is at 1,1\nM is between A and B\nM is between X and C\n\
                 C is at 0,0",
                "1,1",
            ),
            // X defined forwards, as in part one, plus repeated names and a cycle.
            (
                "O is at 0,0\nX is +2,+2 from O\nX is between O and F\nF is at 4,4\n\
                 B is +1,+0 from C\nC is -1,+0 from B",
                "2,2",
            ),
        ] {
            assert_eq!(
                both_part_two(input),
                [Some(expected.into()), Some(expected.into())],
                "{input}"
            );
        }
    }

    #[test]
    fn test_part_two_none() {
        for input in [
            // Not determined: X only relative to an unknown point.
            "X is +1,+0 from Y",
            "X is between Y and Z\nY is at 0,0",
            // Determined but not a whole number.
            "X is between A and B\nA is at 0,0\nB is at 1,0",
            // A contradiction somewhere else (as in part one).
            "X is at 1,1\nY is at 0,0\nY is at 0,1",
            // A midpoint that contradicts a direct location: exact arithmetic makes this a
            // conflict, while part one treats the odd midpoint as merely unknown.
            "X is at 7,7\nX is between A and B\nA is at 0,0\nB is at 1,0",
            // Contradiction found only by elimination.
            "W is between C and X\nW is between C and T\nT is at 1,1\nX is at 2,2",
            // Part one ignores a rule that refers to itself; here it says `0 = 1,1`.
            "X is at 1,1\nZ is +1,+1 from Z",
            // Malformed input.
            "X is near Y",
        ] {
            assert_eq!(both_part_two(input), [None, None], "{input}");
        }
    }

    #[test]
    fn test_part_two_overflow_is_none() {
        // A chain of offsets whose sum exceeds `i64`: `None` (not a panic) in both versions.
        let mut input = String::from("X is at 1,1\nA0 is at 0,0");
        for i in 1..=11 {
            input += &format!("\nA{i} is +900000000000000000,+0 from A{}", i - 1);
        }
        assert_eq!(both_part_two(&input), [None, None]);
        // Ten links still fit.
        let fits = input.rsplit_once('\n').unwrap().0;
        assert_eq!(
            both_part_two(fits),
            [Some("1,1".into()), Some("1,1".into())]
        );
    }

    #[test]
    fn test_ratio() {
        let half = Ratio::ONE.checked_div(Ratio::int(2)).unwrap();
        assert_eq!(half.checked_add(half), Some(Ratio::ONE));
        assert_eq!(Ratio::int(-3).checked_div(Ratio::int(-6)), Some(half));
        assert_eq!(half.to_int(), None);
        assert_eq!(Ratio::ONE.checked_div(Ratio::ZERO), None);
        assert_eq!(Ratio::int(i64::MAX).checked_add(Ratio::ONE), None); // overflow
        assert_eq!(Ratio::int(i64::MIN).checked_mul(Ratio::int(-1)), None);
        // Intermediate results beyond `i64` that reduce back into it (the 128-bit branch).
        let big_half = Ratio::int(i64::MAX).checked_div(Ratio::int(2)).unwrap();
        assert_eq!(
            big_half.checked_mul(Ratio::int(2)),
            Some(Ratio::int(i64::MAX))
        );
        assert_eq!(big_half.checked_mul(Ratio::int(3)), None); // 3 × MAX / 2 doesn't fit
    }

    /// A random linear system built from a hidden true location of every name: alternative
    /// rules agree, some names are hidden (only reachable backwards or by elimination), some are
    /// unrelated, and sometimes a wrong rule makes the whole input contradictory.
    fn random_linear_input(rng: &mut XorShift) -> String {
        let count = 2 + rng.below(12);
        let mut names: Vec<String> = vec!["X".into()];
        names.extend((1..count).map(|i| format!("N{i}")));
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
                    let mirror = format!("M{}", names.len());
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
                        let mirror = format!("M{}", names.len());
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

    #[test]
    fn test_part_two_optimised_matches_naive_on_random_inputs() {
        let mut rng = XorShift(0x2545_F491_4F6C_DD1D);
        let (mut some, mut none, mut needs_more_than_forward) = (0, 0, 0);
        for _ in 0..3000 {
            let input = random_linear_input(&mut rng);
            let naive = solve_linear_naive(&parse_rules(&input).unwrap());
            let rules = Rules::parse(&input).unwrap();
            // Compare every name's location, not just X's.
            let as_map = |known: Vec<Option<Exact>>| -> HashMap<&str, Exact> {
                (rules.names.iter().zip(known))
                    .filter_map(|(&name, point)| Some((name, point?)))
                    .collect()
            };
            assert_eq!(solve_linear_ids(&rules).map(as_map), naive, "{input}");
            assert_eq!(solve_linear(&rules).map(as_map), naive, "{input}");
            let answer = part_two(&input);
            assert_eq!(answer, part_two_naive(&input), "{input}");
            match &answer {
                Some(_) => some += 1,
                None => none += 1,
            }
            // Part one's forward propagation only finds X in the easy cases.
            let forward = rules.id("X").and_then(|x| resolve(&rules)?[x as usize]);
            if answer.is_some() && forward.is_none() {
                needs_more_than_forward += 1;
            }
        }
        // All outcomes must really occur, otherwise the test proves little.
        assert!(
            some > 300 && none > 300 && needs_more_than_forward > 100,
            "some = {some}, none = {none}, needs more than forward = {needs_more_than_forward}"
        );
    }

    #[test]
    fn test_part_two_matches_part_one_where_both_apply() {
        // Where forward propagation finds a whole-number point and no rule is contradictory,
        // the linear system must give the same point.
        let mut rng = XorShift(0x9E37_79B9_7F4A_7C15);
        for _ in 0..500 {
            let input = random_input(&mut rng);
            let rules = Rules::parse(&input).unwrap();
            let (Some(forward), Some(linear)) = (resolve(&rules), solve_linear(&rules)) else {
                continue;
            };
            for (f, e) in forward.iter().zip(&linear) {
                if let Some(point) = *f {
                    assert_eq!(*e, Some(exact(point)), "{input}");
                }
            }
        }
    }
}
