//! Day 7: Lava Flows. Algorithm, optimisations and measurements: `docs/day07.md`.

use std::collections::HashMap;
use std::hash::{BuildHasherDefault, Hasher};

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

/// The location a rule gives, if everything it refers to is known. A midpoint that is not a
/// whole number counts as unknown.
fn evaluate(rule: &Rule, known: &HashMap<&str, Point>) -> Option<Point> {
    match rule {
        Rule::At(point) => Some(*point),
        Rule::Offset((dx, dy), base) => known.get(base).map(|(x, y)| (x + dx, y + dy)),
        Rule::Between(a, b) => midpoint(*known.get(a)?, *known.get(b)?),
    }
}

/// The midpoint of `a` and `b`, or `None` if it is not a whole number.
fn midpoint((ax, ay): Point, (bx, by): Point) -> Option<Point> {
    let (sx, sy) = (ax + bx, ay + by);
    (sx % 2 == 0 && sy % 2 == 0).then_some((sx / 2, sy / 2))
}

/// Forward propagation to a fixed point: repeatedly apply every rule whose inputs are known,
/// until a pass learns nothing new. Order of the lines and cycles don't matter. `None` if two
/// rules give one name different locations. The real input needs 13 passes (12 that learn
/// something and a final one that confirms nothing changes).
pub fn resolve_all<'a>(rules: &[(&'a str, Rule<'a>)]) -> Option<HashMap<&'a str, Point>> {
    let mut known: HashMap<&str, Point> = HashMap::new();
    let mut changed = true;
    while changed {
        changed = false;
        for (name, rule) in rules {
            if known.contains_key(name) {
                continue;
            }
            if let Some(point) = evaluate(rule, &known) {
                known.insert(name, point);
                changed = true;
            }
        }
    }
    let consistent = rules
        .iter()
        .all(|(name, rule)| evaluate(rule, &known).is_none_or(|point| known[name] == point));
    consistent.then_some(known)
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

/// A single name: non-empty, no spaces.
fn name(text: &str) -> Option<&str> {
    (!text.is_empty() && !text.contains(' ')).then_some(text)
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
            Rule::Between(name(a)?, name(rest.strip_prefix("and ")?)?)
        }
        delta => Rule::Offset(parse_point(delta)?, name(rest.strip_prefix("from ")?)?),
    };
    Some((name(target)?, rule))
}

/// A small, fast, non-cryptographic hasher (the idea of rustc's `FxHasher`): per 8 bytes one
/// rotate, xor and multiply. The default `SipHash` resists hash flooding attacks, which this
/// puzzle input doesn't need.
#[derive(Default)]
pub struct FxHasher(u64);

impl Hasher for FxHasher {
    fn write(&mut self, bytes: &[u8]) {
        const K: u64 = 0xf135_7aea_2e62_a9c5;
        let (words, rest) = bytes.as_chunks::<8>();
        for word in words {
            self.0 = (self.0.rotate_left(5) ^ u64::from_le_bytes(*word)).wrapping_mul(K);
        }
        let mut last = [0; 8];
        last[..rest.len()].copy_from_slice(rest);
        self.0 = (self.0.rotate_left(5) ^ u64::from_le_bytes(last)).wrapping_mul(K);
    }

    fn write_u64(&mut self, word: u64) {
        self.0 = (self.0.rotate_left(5) ^ word).wrapping_mul(0xf135_7aea_2e62_a9c5);
    }

    fn finish(&self) -> u64 {
        self.0
    }
}

type FxHashMap<K, V> = HashMap<K, V, BuildHasherDefault<FxHasher>>;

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
    Between(u32, u32),
}

/// The input with every name interned: each distinct name gets the next free ID once, at parse
/// time, so the resolver works with plain `Vec` indexing instead of hashing strings.
pub struct Rules<'a> {
    /// ID -> name.
    pub names: Vec<&'a str>,
    /// `(target ID, rule)` in input order.
    pub rules: Vec<(u32, Op)>,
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
        let mut ids = FxHashMap::with_capacity_and_hasher(name_count, Default::default());
        let mut names = Vec::with_capacity(name_count);
        let mut rules = Vec::with_capacity(line_count);
        let mut long_ids: FxHashMap<&str, u32> = FxHashMap::default();
        let mut intern = |name: &'a str| {
            let add = || {
                names.push(name);
                names.len() as u32 - 1
            };
            match short_key(name) {
                Some(key) => *ids.entry(key).or_insert_with(add),
                None => *long_ids.entry(name).or_insert_with(add),
            }
        };
        for line in lines(input) {
            let (name, rule) = parse_line_fast(line)?;
            let op = match rule {
                Rule::At(point) => Op::At(point),
                Rule::Offset(delta, base) => Op::Offset(delta, intern(base)),
                Rule::Between(a, b) => Op::Between(intern(a), intern(b)),
            };
            rules.push((intern(name), op));
        }
        Some(Self { names, rules })
    }

    pub fn id(&self, name: &str) -> Option<u32> {
        self.names.iter().position(|&n| n == name).map(|i| i as u32)
    }
}

/// [`evaluate`] with IDs: a plain index instead of a hash lookup.
fn evaluate_op(op: Op, known: &[Option<Point>]) -> Option<Point> {
    match op {
        Op::At(point) => Some(point),
        Op::Offset((dx, dy), base) => known[base as usize].map(|(x, y)| (x + dx, y + dy)),
        Op::Between(a, b) => midpoint(known[a as usize]?, known[b as usize]?),
    }
}

/// Intermediate step: the same fixed-point loop as [`resolve_all`], but on interned IDs.
/// Location of every ID (`None` = unknown), or `None` on conflicting rules.
pub fn resolve_passes(rules: &Rules) -> Option<Vec<Option<Point>>> {
    let mut known = vec![None; rules.names.len()];
    let mut changed = true;
    while changed {
        changed = false;
        for &(name, op) in &rules.rules {
            if known[name as usize].is_some() {
                continue;
            }
            if let Some(point) = evaluate_op(op, &known) {
                known[name as usize] = Some(point);
                changed = true;
            }
        }
    }
    let consistent = rules.rules.iter().all(|&(name, op)| {
        evaluate_op(op, &known).is_none_or(|point| known[name as usize] == Some(point))
    });
    consistent.then_some(known)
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
    for &(_, op) in &rules.rules {
        let inputs: &[u32] = match &op {
            Op::At(_) => &[],
            Op::Offset(_, base) => std::slice::from_ref(base),
            Op::Between(a, b) => &[*a, *b],
        };
        for &input in inputs {
            start[input as usize + 1] += 1;
        }
        waiting.push(inputs.len() as u8);
    }
    for i in 0..n {
        start[i + 1] += start[i];
    }
    let mut fill = start.clone();
    let mut users = vec![0u32; start[n] as usize];
    for (r, &(_, op)) in rules.rules.iter().enumerate() {
        let (a, b) = match op {
            Op::At(_) => continue,
            Op::Offset(_, base) => (base, None),
            Op::Between(a, b) => (a, Some(b)),
        };
        for input in std::iter::once(a).chain(b) {
            users[fill[input as usize] as usize] = r as u32;
            fill[input as usize] += 1;
        }
    }

    let mut known: Vec<Option<Point>> = vec![None; n];
    // Names that became known but whose dependents were not visited yet.
    let mut stack: Vec<u32> = Vec::new();
    // Evaluates a rule whose inputs are all known; `false` on a conflict.
    let fire = |r: usize, known: &mut [Option<Point>], stack: &mut Vec<u32>| {
        let (name, op) = rules.rules[r];
        match (evaluate_op(op, known), known[name as usize]) {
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

pub fn part_two(_input: &str) -> Option<u64> {
    None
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

    /// Tiny xorshift generator: no `rand` dependency, reproducible inputs.
    struct Rng(u64);

    impl Rng {
        fn next(&mut self) -> u64 {
            self.0 ^= self.0 << 13;
            self.0 ^= self.0 >> 7;
            self.0 ^= self.0 << 17;
            self.0
        }

        fn below(&mut self, n: usize) -> usize {
            (self.next() % n as u64) as usize
        }
    }

    /// A random input built from a hidden true location of every name, so alternative rules
    /// for one name agree. A few rules are made wrong on purpose (conflicts, odd midpoints),
    /// some names are only referenced, never defined, and some rules form cycles.
    fn random_input(rng: &mut Rng) -> String {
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
        for i in (1..lines.len()).rev() {
            lines.swap(i, rng.below(i + 1));
        }
        lines.join("\n")
    }

    #[test]
    fn test_optimised_matches_naive_on_random_inputs() {
        let mut rng = Rng(0x9E37_79B9_7F4A_7C15);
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

    #[test]
    fn test_part_two() {
        let result = part_two(&advent_of_code::template::read_file("examples", DAY));
        assert_eq!(result, None);
    }
}
