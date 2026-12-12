//! Criterion benchmarks for day 5. Run with `cargo bench --bench day05`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::collections::HashSet;
use std::hint::black_box;

advent_of_code::include_solution!(day05 = "../src/bin/05.rs");

fn bench_day05(c: &mut Criterion) {
    let input = advent_of_code::bench_input(5, None);
    let ops = day05::parse_ops(&input).unwrap();
    // Both versions (and every "seen" set below) must agree before comparing their speed.
    let expected = day05::part_one_naive(&input);
    assert_eq!(day05::part_one(&input), expected);

    let mut group = c.benchmark_group("day05");
    advent_of_code::bench_fns!(
        group,
        &input,
        day05::part_one_naive,
        day05::part_one,
        day05::parse_buttons,
        day05::parse_ops,
    );

    // The same search with three different "seen" sets: std SipHash, Fx hash, bitmap + Fx.
    let with_sip = |ops: &[day05::Op]| {
        let mut seen = HashSet::new();
        day05::sum_reachable_with(ops, 3, |value| seen.insert(value))
    };
    let with_fx = |ops: &[day05::Op]| {
        let mut seen = advent_of_code::fx::FxHashSet::default();
        day05::sum_reachable_with(ops, 3, |value| seen.insert(value))
    };
    let with_bitmap = |ops: &[day05::Op]| day05::sum_reachable(ops, 3);
    assert_eq!(with_sip(&ops), expected);
    assert_eq!(with_fx(&ops), expected);
    assert_eq!(with_bitmap(&ops), expected);
    group.bench_function("search_siphash", |b| b.iter(|| with_sip(black_box(&ops))));
    group.bench_function("search_fxhash", |b| b.iter(|| with_fx(black_box(&ops))));
    group.bench_function("search_bitmap", |b| b.iter(|| with_bitmap(black_box(&ops))));
    group.finish();
}

fn bench_day05_part_two(c: &mut Criterion) {
    let input = advent_of_code::bench_input(5, None);
    let ops = day05::parse_ops(&input).unwrap();
    let max = day05::DISPLAY_MAX;
    // Both versions (and every "seen" set below) must agree before comparing their speed.
    let expected = day05::part_two_naive(&input).unwrap();
    assert_eq!(day05::part_two(&input), Some(expected));

    let mut group = c.benchmark_group("day05_part2");
    advent_of_code::bench_fns!(group, &input, day05::part_two_naive, day05::part_two,);

    // The same depth-first search with four "seen" sets: std SipHash, Fx hash, the part-one
    // bitmap (values below 4096) + Fx, and a bitmap with one bit for every value up to 9999.
    let with_sip = |ops: &[day05::Op]| {
        let mut seen = HashSet::new();
        day05::sum_reachable_bounded_with(ops, max, |value| seen.insert(value))
    };
    let with_fx = |ops: &[day05::Op]| {
        let mut seen = advent_of_code::fx::FxHashSet::default();
        day05::sum_reachable_bounded_with(ops, max, |value| seen.insert(value))
    };
    let with_seen = |ops: &[day05::Op]| {
        let mut seen = day05::Seen::new();
        day05::sum_reachable_bounded_with(ops, max, |value| seen.insert(value))
    };
    let with_bitmap = |ops: &[day05::Op]| day05::sum_reachable_bounded(ops, max);
    assert_eq!(with_sip(&ops), expected);
    assert_eq!(with_fx(&ops), expected);
    assert_eq!(with_seen(&ops), expected);
    assert_eq!(with_bitmap(&ops), expected);
    group.bench_function("search2_siphash", |b| b.iter(|| with_sip(black_box(&ops))));
    group.bench_function("search2_fxhash", |b| b.iter(|| with_fx(black_box(&ops))));
    group.bench_function("search2_seen_4096", |b| {
        b.iter(|| with_seen(black_box(&ops)))
    });
    group.bench_function("search2_bitmap", |b| {
        b.iter(|| with_bitmap(black_box(&ops)))
    });

    // Cost of one button on every display value (shows which operations dominate the search).
    for (index, op) in ops.iter().enumerate() {
        let kind = match op {
            day05::Op::Append { .. } => "append",
            day05::Op::Multiply(_) => "multiply",
            day05::Op::Divide(_) => "divide",
            day05::Op::ReplaceDigit(..) | day05::Op::Replace { .. } => "replace",
            day05::Op::Octal => "octal",
            day05::Op::Backspace => "backspace",
        };
        group.bench_function(format!("apply_all_values/{index}_{kind}"), |b| {
            b.iter(|| {
                (0..=max)
                    .filter_map(|value| day05::apply(black_box(value), op))
                    .fold(0u64, u64::wrapping_add)
            })
        });
    }

    // The [A->B] buttons with the general digit buffer (compare with their `apply_all_values`,
    // which takes the single-digit fast path).
    for (index, op) in ops.iter().enumerate() {
        let (from, to) = match op {
            day05::Op::ReplaceDigit(from, to) => (vec![*from], vec![*to]),
            day05::Op::Replace { from, to } => (from.clone(), to.clone()),
            _ => continue,
        };
        group.bench_function(format!("replace_general_all_values/{index}"), |b| {
            b.iter(|| {
                (0..=max)
                    .filter_map(|value| day05::replace_digits_general(black_box(value), &from, &to))
                    .fold(0u64, u64::wrapping_add)
            })
        });
    }
    group.finish();
}

criterion_group!(benches, bench_day05, bench_day05_part_two);
criterion_main!(benches);
