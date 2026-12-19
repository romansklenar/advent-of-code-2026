// Package aoctest holds the assertions every day's tests and benchmarks share, so that a day's
// _test.go only lists its versions and inputs.
//
// A part usually has two versions: the first straightforward one (naive, the oracle) and the
// optimised one (since 2026-12-19 the shared reference algorithm, still named "optimised" so the
// cross-language benchmark scripts keep finding it). Where the port's fastest solution differs
// from the reference, With adds it as a third version, "best". Every assertion runs every
// version, so tests check them all at once.
//
// The first version of several (the naive one) may refuse an input with aoc.ErrUnsupported (a
// naive search that would not finish); it then abstains from Expect, Agree and Bench instead of
// failing them. The other versions never abstain.
package aoctest

import (
	"errors"
	"fmt"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// Version is one implementation of a part, e.g. {"naive", PartOneNaive}.
type Version[T any] struct {
	Name  string
	Solve func(string) (T, error)
}

// V names one version of a part: aoctest.V("naive", PartOneNaive).
func V[T any](name string, solve func(string) (T, error)) Version[T] {
	return Version[T]{Name: name, Solve: solve}
}

// Versions lists a part's implementations, the naive one (the oracle) first.
type Versions[T comparable] []Version[T]

// One is a part with a single version (or a single version picked out for a check).
func One[T comparable](name string, solve func(string) (T, error)) Versions[T] {
	return Versions[T]{V(name, solve)}
}

// NaiveAndOptimised is the usual pair of versions of a part.
func NaiveAndOptimised[T comparable](naive, optimised func(string) (T, error)) Versions[T] {
	return Versions[T]{V("naive", naive), V("optimised", optimised)}
}

// With returns a copy of vs with one more version at the end, e.g. the port's fastest solution:
// partOne.With("best", PartOneBest). vs itself is left as it was.
func (vs Versions[T]) With(name string, solve func(string) (T, error)) Versions[T] {
	return append(vs[:len(vs):len(vs)], V(name, solve))
}

// abstains reports whether version i refuses input and may stay out of a check: only the first
// version of several (the naive one) may.
func (vs Versions[T]) abstains(i int, err error) bool {
	return i == 0 && len(vs) > 1 && errors.Is(err, aoc.ErrUnsupported)
}

// Expect checks that every version returns want for input.
func (vs Versions[T]) Expect(t testing.TB, input string, want T) {
	t.Helper()
	for i, v := range vs {
		got, err := v.Solve(input)
		if vs.abstains(i, err) {
			continue
		}
		if err != nil {
			t.Errorf("%s(%s): unexpected error %v, want %v", v.Name, short(input), err, want)
		} else if got != want {
			t.Errorf("%s(%s) = %v, want %v", v.Name, short(input), got, want)
		}
	}
}

// ExpectErr checks that every version fails on input with an error matching target
// (aoc.ErrNoAnswer, aoc.ErrInput, aoc.ErrUnsupported or a day's error wrapping one of them).
func (vs Versions[T]) ExpectErr(t testing.TB, input string, target error) {
	t.Helper()
	for _, v := range vs {
		got, err := v.Solve(input)
		if !errors.Is(err, target) {
			t.Errorf("%s(%s) = %v, %v; want error %v", v.Name, short(input), got, err, target)
		}
	}
}

// Agree checks that every version gives what the first one that does not abstain (normally the
// naive one) gives: the same answer, or an error of the same kind. Errors outside the aoc kinds
// always fail.
func (vs Versions[T]) Agree(t testing.TB, input string) {
	t.Helper()
	ref := -1
	var want T
	var wantErr error
	for i, v := range vs {
		got, err := v.Solve(input)
		switch {
		case kind(err) == "other error":
			t.Errorf("%s(%s): error %v is none of the aoc kinds", v.Name, short(input), err)
		case vs.abstains(i, err):
		case ref < 0:
			ref, want, wantErr = i, got, err
		case kind(err) != kind(wantErr) || (err == nil && got != want):
			t.Errorf("%s(%s) = %v, %v; %s gives %v, %v",
				v.Name, short(input), got, err, vs[ref].Name, want, wantErr)
		}
	}
}

// Bench first checks that the versions agree on input (so `go test -bench . -benchtime 1x`
// in CI is an agreement check on the examples), then benchmarks each as a sub-benchmark.
func (vs Versions[T]) Bench(b *testing.B, input string) {
	b.Helper()
	vs.Agree(b, input)
	for i, v := range vs {
		b.Run(v.Name, func(b *testing.B) {
			if _, err := v.Solve(input); vs.abstains(i, err) {
				b.Skipf("%s refuses this input: %v", v.Name, err)
			}
			b.ReportAllocs()
			for b.Loop() {
				_, _ = v.Solve(input)
			}
		})
	}
}

// Answer re-runs a part on the real input and compares it with the accepted answer in
// data/answers.txt, as the subtest partP. It skips when the input or the answer is missing
// (e.g. in CI); a skipped part does not stop the other parts' checks.
func Answer[T any](t *testing.T, day, part int, solve func(string) (T, error)) {
	t.Helper()
	t.Run(fmt.Sprintf("part%d", part), func(t *testing.T) { answer(t, day, part, solve) })
}

// AnswerNamed is Answer for another version of the same part, as the subtest partP-name (e.g.
// part1-best), so that its result is reported separately.
func AnswerNamed[T any](t *testing.T, day, part int, name string, solve func(string) (T, error)) {
	t.Helper()
	t.Run(fmt.Sprintf("part%d-%s", part, name), func(t *testing.T) { answer(t, day, part, solve) })
}

func answer[T any](t *testing.T, day, part int, solve func(string) (T, error)) {
	t.Helper()
	want, ok := aoc.Answers()[aoc.Part{Day: day, Part: part}]
	if !ok {
		t.Skip("no accepted answer in data/answers.txt")
	}
	got, err := solve(RealInput(t, day))
	if err != nil {
		t.Fatalf("day %02d part %d: %v", day, part, err)
	}
	if s := fmt.Sprint(got); s != want {
		t.Errorf("day %02d part %d = %s, accepted answer %s", day, part, s, want)
	}
}

// RealInput returns the day's real puzzle input, or skips the test when it is missing (CI).
func RealInput(t testing.TB, day int) string {
	t.Helper()
	input, ok := aoc.Input(day)
	if !ok {
		t.Skipf("%s is missing", aoc.InputPath(day))
	}
	return input
}

func kind(err error) string {
	switch {
	case err == nil:
		return "ok"
	case errors.Is(err, aoc.ErrNoAnswer):
		return "no answer"
	case errors.Is(err, aoc.ErrInput):
		return "malformed input"
	case errors.Is(err, aoc.ErrUnsupported):
		return "unsupported input"
	default:
		return "other error"
	}
}

// short keeps failure messages readable when the input is long.
func short(input string) string {
	const limit = 60
	if len(input) > limit {
		return fmt.Sprintf("%q…(%d bytes)", input[:limit], len(input))
	}
	return fmt.Sprintf("%q", input)
}
