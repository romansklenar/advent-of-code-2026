//! Day 11: Sprawling Warehouse. Algorithm, optimisations and measurements: `docs/day11.md`.
advent_of_code::solution!(11);

/// The optional condition of an instruction.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Guard {
    Always,
    /// `if acc < y`
    Below(i128),
    /// `if acc > y`
    Above(i128),
}

/// An inclusive interval of accumulator values.
type Interval = (i128, i128);

impl Guard {
    fn holds(self, acc: i128) -> bool {
        match self {
            Guard::Always => true,
            Guard::Below(y) => acc < y,
            Guard::Above(y) => acc > y,
        }
    }

    /// Splits `lo..=hi` into the part where the instruction runs and the part where it is
    /// skipped. The run part is a half-line (or everything), so each part is one interval.
    fn split(self, lo: i128, hi: i128) -> (Option<Interval>, Option<Interval>) {
        let interval = |a: i128, b: i128| (a <= b).then_some((a, b));
        match self {
            Guard::Always => (interval(lo, hi), None),
            Guard::Below(y) => (interval(lo, hi.min(y - 1)), interval(lo.max(y), hi)),
            Guard::Above(y) => (interval(lo.max(y + 1), hi), interval(lo, hi.min(y))),
        }
    }
}

/// One instruction: `acc = acc + x` (`negate` false) or `acc = x - acc` (`negate` true),
/// run only when its guard holds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Instruction {
    pub negate: bool,
    pub x: i128,
    pub guard: Guard,
}

impl Instruction {
    fn apply(&self, acc: i128) -> i128 {
        if self.negate {
            self.x - acc
        } else {
            acc + self.x
        }
    }

    /// The values that the operation (ignoring the guard) maps into `lo..=hi`:
    /// `acc + x` is undone by subtracting `x`, `x - acc` is its own inverse.
    fn undo(&self, lo: i128, hi: i128) -> Interval {
        if self.negate {
            (self.x - hi, self.x - lo)
        } else {
            (lo - self.x, hi - self.x)
        }
    }
}

pub fn parse(input: &str) -> Vec<Instruction> {
    input
        .lines()
        .map(str::trim)
        .filter(|l| !l.is_empty())
        .map(|line| {
            let rest = line.strip_prefix("acc = ").expect("acc = ...");
            let (expr, guard) = match rest.split_once(" if acc ") {
                Some((e, g)) => {
                    let (op, y) = g.split_once(' ').expect("guard");
                    let y = y.parse().expect("guard value");
                    let guard = match op {
                        "<" => Guard::Below(y),
                        ">" => Guard::Above(y),
                        _ => panic!("unknown guard operator {op:?}"),
                    };
                    (e, guard)
                }
                None => (rest, Guard::Always),
            };
            let (negate, x) = if let Some(x) = expr.strip_prefix("acc + ") {
                (false, x.parse().expect("x"))
            } else {
                let x = expr.strip_suffix(" - acc").expect("x - acc");
                (true, x.parse().expect("x"))
            };
            Instruction { negate, x, guard }
        })
        .collect()
}

pub fn run(program: &[Instruction], mut acc: i128) -> i128 {
    for ins in program {
        if ins.guard.holds(acc) {
            acc = ins.apply(acc);
        }
    }
    acc
}

pub fn part_one_naive(input: &str) -> Option<i128> {
    Some(run(&parse(input), 2026))
}

/// Reads an optionally negative decimal number at `bytes[*i..]` and moves `*i` past it.
fn number(bytes: &[u8], i: &mut usize) -> i128 {
    let negative = bytes[*i] == b'-';
    if negative {
        *i += 1;
    }
    let start = *i;
    let mut n: i128 = 0;
    while let Some(d) = bytes.get(*i).filter(|b| b.is_ascii_digit()) {
        n = n * 10 + (d - b'0') as i128;
        *i += 1;
    }
    assert!(*i > start, "expected a number at byte {start}");
    if negative { -n } else { n }
}

/// Checks that `bytes[*i..]` starts with `text` and moves `*i` past it.
#[inline(always)]
fn literal(bytes: &[u8], i: &mut usize, text: &[u8]) {
    if !bytes[*i..].starts_with(text) {
        unexpected(text, *i);
    }
    *i += text.len();
}

/// The panic of [`literal`], kept out of line so the check itself stays a few instructions.
#[cold]
#[inline(never)]
fn unexpected(text: &[u8], at: usize) -> ! {
    panic!("expected {:?} at byte {at}", String::from_utf8_lossy(text))
}

/// Byte-level parser for the same grammar as [`parse`]: `acc = ` followed by `acc + X` or
/// `X - acc`, then optionally ` if acc < Y` / ` if acc > Y`. Every fixed part is checked.
pub fn parse_fast(input: &str) -> Vec<Instruction> {
    let bytes = input.as_bytes();
    let mut program = Vec::with_capacity(bytes.len() / 24);
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i].is_ascii_whitespace() {
            i += 1;
            continue;
        }
        literal(bytes, &mut i, b"acc = ");
        let negate = !bytes[i..].starts_with(b"acc + ");
        let x = if negate {
            let x = number(bytes, &mut i);
            literal(bytes, &mut i, b" - acc");
            x
        } else {
            i += 6; // "acc + ", checked above
            number(bytes, &mut i)
        };
        let guard = if bytes[i..].starts_with(b" if acc ") {
            let guard = match bytes[i + 8] {
                b'<' => Guard::Below,
                b'>' => Guard::Above,
                op => panic!("unknown guard operator {:?}", op as char),
            };
            i += 9;
            literal(bytes, &mut i, b" ");
            guard(number(bytes, &mut i))
        } else {
            Guard::Always
        };
        program.push(Instruction { negate, x, guard });
    }
    program
}

pub fn part_one(input: &str) -> Option<i128> {
    Some(run(&parse_fast(input), 2026))
}

/// A piece of the program's input domain: for every `x` in `lo..=hi` the accumulator
/// equals `sign * x + offset`.
#[derive(Clone, Copy, Debug)]
pub struct Piece {
    pub lo: i128,
    pub hi: i128,
    pub sign: i128,
    pub offset: i128,
}

/// Runs the program symbolically on all integers at once: every guard splits a piece where
/// `sign * x + offset` crosses its threshold. Pieces are never merged, so their number can
/// double with every guard (exponential): this does not finish on the real input (93 guards)
/// and is kept only as an independent check in the tests on small programs. The starting
/// domain ±2^100 stands for "all integers": far beyond anything the program produces.
pub fn pieces(program: &[Instruction]) -> Vec<Piece> {
    const INF: i128 = 1 << 100;
    let mut pieces = vec![Piece {
        lo: -INF,
        hi: INF,
        sign: 1,
        offset: 0,
    }];
    for ins in program {
        let mut next = Vec::with_capacity(pieces.len() * 2);
        for p in pieces {
            let (taken, kept) = split(p, ins.guard);
            if let Some(mut t) = taken {
                if ins.negate {
                    t.sign = -t.sign;
                    t.offset = ins.x - t.offset;
                } else {
                    t.offset += ins.x;
                }
                next.push(t);
            }
            next.extend(kept);
        }
        pieces = next;
    }
    pieces
}

/// Splits a piece by a guard: (holds, does not hold), in x (input) coordinates.
fn split(p: Piece, guard: Guard) -> (Option<Piece>, Option<Piece>) {
    let (y, below) = match guard {
        Guard::Always => return (Some(p), None),
        Guard::Below(y) => (y, true),
        Guard::Above(y) => (y, false),
    };
    // acc = y at x = t; the guard holds for x < t when acc grows with x and asks for
    // `acc < y`, or acc shrinks with x and asks for `acc > y`; otherwise for x > t.
    let t = (y - p.offset) * p.sign; // sign is ±1, its own inverse
    let piece = |lo: i128, hi: i128| (lo <= hi).then_some(Piece { lo, hi, ..p });
    if below == (p.sign == 1) {
        (piece(p.lo, p.hi.min(t - 1)), piece(p.lo.max(t), p.hi))
    } else {
        (piece(p.lo.max(t + 1), p.hi), piece(p.lo, p.hi.min(t)))
    }
}

/// Number of integers `x` with `run(program, x) == target`.
pub fn count_preimages(program: &[Instruction], target: i128) -> u64 {
    pieces(program)
        .iter()
        .filter(|p| {
            let x = (target - p.offset) * p.sign;
            p.lo <= x && x <= p.hi
        })
        .count() as u64
}

pub fn part_two_forward(input: &str) -> Option<u64> {
    Some(count_preimages(&parse(input), 2026))
}

/// Appends `interval` to a sorted list, merging it into the last interval if they overlap
/// or touch.
fn push_merged(out: &mut Vec<Interval>, (lo, hi): Interval) {
    match out.last_mut() {
        Some(last) if lo <= last.1 + 1 => last.1 = last.1.max(hi),
        _ => out.push((lo, hi)),
    }
}

/// The accumulator values before `ins` that end up in `after` (one step backwards).
/// Intervals stay bounded (they start at one point), so no "infinity" is needed.
fn preimage(ins: &Instruction, after: &[Interval]) -> Vec<Interval> {
    let mut before = Vec::with_capacity(after.len() * 2);
    for &(lo, hi) in after {
        // Ran: the values the operation maps into the interval, where the guard holds.
        let (a, b) = ins.undo(lo, hi);
        before.extend(ins.guard.split(a, b).0);
        // Skipped: the interval itself, where the guard does not hold.
        before.extend(ins.guard.split(lo, hi).1);
    }
    before.sort_unstable();
    let mut out = Vec::with_capacity(before.len());
    for interval in before {
        push_merged(&mut out, interval);
    }
    out
}

/// All inputs that the program maps to `target`, as disjoint intervals.
pub fn inputs_for(program: &[Instruction], target: i128) -> Vec<Interval> {
    program
        .iter()
        .rev()
        .fold(vec![(target, target)], |ranges, ins| preimage(ins, &ranges))
}

/// Number of integers in the intervals (`None` if it does not fit in a `u64`). Always
/// finite: an instruction splits the integers into at most two parts and is one-to-one
/// on each (`acc + x` or `x - acc`), so every value has at most 2 preimages per
/// instruction and at most 2^n for the whole program.
fn count(ranges: &[Interval]) -> Option<u64> {
    u64::try_from(ranges.iter().map(|&(lo, hi)| hi - lo + 1).sum::<i128>()).ok()
}

pub fn part_two_naive(input: &str) -> Option<u64> {
    count(&inputs_for(&parse(input), 2026))
}

/// Like [`preimage`], without sorting: undoing `acc + x` keeps the sorted order of the
/// intervals and undoing `x - acc` reverses it, and the skipped parts keep their places.
/// So the result is the merge of two sorted lists, done in one linear pass into `out`.
/// Without a guard the undone list already is the answer (shifting or mirroring keeps the
/// intervals disjoint and apart).
fn preimage_merge(
    ins: &Instruction,
    after: &[Interval],
    ran: &mut Vec<Interval>,
    out: &mut Vec<Interval>,
) {
    let undone = |&(lo, hi): &Interval| ins.undo(lo, hi);
    out.clear();
    if ins.guard == Guard::Always {
        if ins.negate {
            out.extend(after.iter().rev().map(undone));
        } else {
            out.extend(after.iter().map(undone));
        }
        return;
    }
    let ran_part = |interval: Interval| ins.guard.split(interval.0, interval.1).0;
    ran.clear();
    if ins.negate {
        ran.extend(after.iter().rev().map(undone).filter_map(ran_part));
    } else {
        ran.extend(after.iter().map(undone).filter_map(ran_part));
    }
    let skipped = after
        .iter()
        .filter_map(|&(lo, hi)| ins.guard.split(lo, hi).1);
    let mut ran_iter = ran.iter().copied().peekable();
    for interval in skipped {
        while let Some(r) = ran_iter.next_if(|r| r.0 < interval.0) {
            push_merged(out, r);
        }
        push_merged(out, interval);
    }
    ran_iter.for_each(|r| push_merged(out, r));
}

/// [`inputs_for`] with the linear merge and reused buffers.
pub fn inputs_for_merge(program: &[Instruction], target: i128) -> Vec<Interval> {
    let mut current = vec![(target, target)];
    let mut next = Vec::new();
    let mut ran = Vec::new();
    for ins in program.iter().rev() {
        preimage_merge(ins, &current, &mut ran, &mut next);
        std::mem::swap(&mut current, &mut next);
    }
    current
}

pub fn part_two(input: &str) -> Option<u64> {
    count(&inputs_for_merge(&parse_fast(input), 2026))
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::rng::XorShift;
    use advent_of_code::template::read_file;

    /// A random program of 1–12 instructions with small constants, as text.
    fn random_program(rng: &mut XorShift) -> String {
        let mut text = String::new();
        for _ in 0..1 + rng.below(12) {
            let x = rng.below(101) as i64 - 50;
            if rng.below(2) == 0 {
                text += &format!("acc = acc + {x}");
            } else {
                text += &format!("acc = {x} - acc");
            }
            match rng.below(3) {
                0 => text += &format!(" if acc < {}", rng.below(121) as i64 - 60),
                1 => text += &format!(" if acc > {}", rng.below(121) as i64 - 60),
                _ => {}
            }
            text.push('\n');
        }
        text
    }

    #[test]
    fn test_parsers_agree() {
        let mut rng = XorShift(0x1111_2026_0000_0001);
        for _ in 0..500 {
            let text = random_program(&mut rng);
            assert_eq!(parse_fast(&text), parse(&text), "{text}");
        }
        assert_eq!(
            parse_fast(&read_file("examples", DAY)),
            parse(&read_file("examples", DAY))
        );
    }

    #[test]
    fn test_part_two_versions_agree_on_random_programs() {
        let mut rng = XorShift(0x1111_2026_0000_0002);
        let mut nonzero = 0;
        for _ in 0..1000 {
            let text = random_program(&mut rng);
            let program = parse(&text);
            let target = rng.below(81) as i128 - 40;
            let naive = inputs_for(&program, target);
            let fast = inputs_for_merge(&program, target);
            assert_eq!(fast, naive, "{text}");
            // Brute force: x is a solution exactly when it lies in one of the intervals.
            for x in -400..=400 {
                let inside = fast.iter().any(|&(lo, hi)| lo <= x && x <= hi);
                assert_eq!(run(&program, x) == target, inside, "{text} x = {x}");
            }
            let n = count(&fast).unwrap();
            assert_eq!(count_preimages(&program, target), n, "{text}");
            assert!(n <= 1 << program.len(), "{text}");
            nonzero += usize::from(n > 0);
        }
        assert!(nonzero > 100, "too few cases with solutions: {nonzero}");
    }

    #[test]
    #[should_panic(expected = "unknown guard operator")]
    fn test_fast_parser_rejects_unknown_operator() {
        parse_fast("acc = acc + 1 if acc == 5\n");
    }

    #[test]
    #[should_panic(expected = "expected a number")]
    fn test_fast_parser_rejects_missing_number() {
        parse_fast("acc = acc + +5\n");
    }

    #[test]
    #[should_panic(expected = "expected a number")]
    fn test_fast_parser_checks_fixed_parts() {
        // `acc - 5` is not in the grammar; it must not be read as `acc + 5`.
        parse_fast("acc = acc - 5\n");
    }

    #[test]
    #[should_panic(expected = "expected \" - acc\"")]
    fn test_fast_parser_checks_the_mirror_form() {
        // `5 + acc` must not be read as `5 - acc`.
        parse_fast("acc = 5 + acc\n");
    }

    #[test]
    #[should_panic(expected = "unknown guard operator")]
    fn test_strict_parser_rejects_unknown_operator() {
        parse("acc = acc + 1 if acc <= 5\n");
    }

    #[test]
    fn test_preimage_bounds() {
        // A program without instructions maps only 2026 to 2026.
        assert_eq!(part_two(""), Some(1));
        // One guarded instruction: 2026 can come from the skipped side (2026 itself) and
        // from the side where it runs; both only when the preimage lies on that side.
        assert_eq!(part_two("acc = 4052 - acc if acc > 3000\n"), Some(1));
        assert_eq!(part_two("acc = 4052 - acc if acc < 3000\n"), Some(1));
        assert_eq!(part_two("acc = acc + 0 if acc < 3000\n"), Some(1));
        assert_eq!(part_two("acc = 5000 - acc if acc > 2500\n"), Some(2));
    }

    #[test]
    fn test_part_one() {
        assert_eq!(part_one(&read_file("examples", DAY)), Some(3545));
        // The worked example from the statement: 11 -> 8 -> 85, and the guard demo.
        let prog = parse("acc = acc + -3\nacc = 93 - acc\n");
        assert_eq!(run(&prog, 11), 85);
        let guard = parse("acc = acc + 10 if acc < 100\nacc = acc + 10 if acc < 100\n");
        assert_eq!(run(&guard, 90), 100);
    }

    #[test]
    fn test_part_two() {
        assert_eq!(part_two(&read_file("examples", DAY)), Some(40));
        assert_eq!(part_two_forward(&read_file("examples", DAY)), Some(40));
        // Brute force over a window that contains every solution of the example.
        let program = parse(&read_file("examples", DAY));
        let brute: Vec<i128> = (-20_000..20_000)
            .filter(|&x| run(&program, x) == 2026)
            .collect();
        assert_eq!(brute.len(), 40);
        assert_eq!((brute[0], brute[39]), (412, 507));
    }
}
