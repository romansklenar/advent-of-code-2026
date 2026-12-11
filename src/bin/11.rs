advent_of_code::solution!(11);

/// One instruction: `acc = acc + x` (`negate` false) or `acc = x - acc` (`negate` true),
/// optionally guarded by `acc < y` or `acc > y`.
#[derive(Clone, Copy, Debug)]
pub struct Instruction {
    pub negate: bool,
    pub x: i128,
    pub guard: Option<(bool, i128)>, // (is_less_than, y)
}

pub fn parse(input: &str) -> Vec<Instruction> {
    input
        .lines()
        .filter(|l| !l.trim().is_empty())
        .map(|line| {
            let rest = line.trim().strip_prefix("acc = ").expect("acc = ...");
            let (expr, guard) = match rest.split_once(" if acc ") {
                Some((e, g)) => {
                    let (op, y) = g.split_once(' ').expect("guard");
                    (e, Some((op == "<", y.parse().expect("guard value"))))
                }
                None => (rest, None),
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
        let active = match ins.guard {
            None => true,
            Some((true, y)) => acc < y,
            Some((false, y)) => acc > y,
        };
        if active {
            acc = if ins.negate { ins.x - acc } else { acc + ins.x };
        }
    }
    acc
}

pub fn part_one(input: &str) -> Option<i128> {
    Some(run(&parse(input), 2026))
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

/// "Infinity" for the unbounded ends: far beyond any value the program can produce.
const INF: i128 = 1 << 100;

/// Runs the program symbolically on all integers at once: every guard splits a piece where
/// `sign * x + offset` crosses its threshold.
pub fn pieces(program: &[Instruction]) -> Vec<Piece> {
    let mut pieces = vec![Piece {
        lo: -INF,
        hi: INF,
        sign: 1,
        offset: 0,
    }];
    for ins in program {
        let mut next = Vec::with_capacity(pieces.len() * 2);
        for p in pieces {
            // Split p into the part where the guard holds and the part where it does not.
            let (taken, kept) = match ins.guard {
                None => (Some(p), None),
                Some((less, y)) => split(p, less, y),
            };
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

/// Splits a piece by the guard `acc < y` (`less`) or `acc > y`: (holds, does not hold).
fn split(p: Piece, less: bool, y: i128) -> (Option<Piece>, Option<Piece>) {
    // acc = sign * x + offset. Find the x range where the guard holds.
    // With sign = 1: acc < y <=> x < y - offset; with sign = -1: acc < y <=> x > offset - y.
    let (holds_lo, holds_hi) = match (less, p.sign) {
        (true, 1) => (-INF, y - p.offset - 1),
        (true, _) => (p.offset - y + 1, INF),
        (false, 1) => (y - p.offset + 1, INF),
        (false, _) => (-INF, p.offset - y - 1),
    };
    let lo = p.lo.max(holds_lo);
    let hi = p.hi.min(holds_hi);
    let piece = |lo: i128, hi: i128| (lo <= hi).then_some(Piece { lo, hi, ..p });
    let taken = piece(lo, hi);
    // The complement is one interval because the guard's x range is a half-line.
    let kept = if holds_lo == -INF {
        piece(hi.max(p.lo - 1) + 1, p.hi)
    } else {
        piece(p.lo, lo.min(p.hi + 1) - 1)
    };
    (taken, kept)
}

/// Number of integers `x` with `run(program, x) == target`.
pub fn count_preimages(program: &[Instruction], target: i128) -> u64 {
    pieces(program)
        .iter()
        .filter(|p| {
            let x = (target - p.offset) * p.sign; // sign is ±1, so it is its own inverse
            p.lo <= x && x <= p.hi
        })
        .count() as u64
}

pub fn part_two_forward(input: &str) -> Option<u64> {
    Some(count_preimages(&parse(input), 2026))
}

/// Sorted, disjoint, non-adjacent inclusive intervals.
fn normalise(mut ranges: Vec<(i128, i128)>) -> Vec<(i128, i128)> {
    ranges.sort_unstable();
    let mut out: Vec<(i128, i128)> = Vec::with_capacity(ranges.len());
    for (lo, hi) in ranges {
        match out.last_mut() {
            Some(last) if lo <= last.1 + 1 => last.1 = last.1.max(hi),
            _ => out.push((lo, hi)),
        }
    }
    out
}

/// The accumulator values before `ins` that end up in `after` (one step backwards).
fn preimage(ins: &Instruction, after: &[(i128, i128)]) -> Vec<(i128, i128)> {
    // Accumulator values where the instruction runs: a half-line (or everything).
    let (run_lo, run_hi) = match ins.guard {
        None => (-INF, INF),
        Some((true, y)) => (-INF, y - 1),
        Some((false, y)) => (y + 1, INF),
    };
    let mut before = Vec::with_capacity(after.len() * 2);
    for &(lo, hi) in after {
        // Ran: acc' = acc + x  =>  acc = acc' - x;   acc' = x - acc  =>  acc = x - acc'.
        let (a, b) = if ins.negate {
            (ins.x - hi, ins.x - lo)
        } else {
            (lo - ins.x, hi - ins.x)
        };
        let (a, b) = (a.max(run_lo), b.min(run_hi));
        if a <= b {
            before.push((a, b));
        }
        // Skipped: the value is unchanged, outside the run range.
        if ins.guard.is_some() {
            for (a, b) in [(lo, hi.min(run_lo - 1)), (lo.max(run_hi + 1), hi)] {
                if a <= b {
                    before.push((a, b));
                }
            }
        }
    }
    normalise(before)
}

/// All inputs that the program maps to `target`, as disjoint intervals.
pub fn inputs_for(program: &[Instruction], target: i128) -> Vec<(i128, i128)> {
    program
        .iter()
        .rev()
        .fold(vec![(target, target)], |ranges, ins| preimage(ins, &ranges))
}

pub fn part_two(input: &str) -> Option<u64> {
    let ranges = inputs_for(&parse(input), 2026);
    u64::try_from(ranges.iter().map(|&(lo, hi)| hi - lo + 1).sum::<i128>()).ok()
}

#[cfg(test)]
mod tests {
    use super::*;
    use advent_of_code::template::read_file;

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
