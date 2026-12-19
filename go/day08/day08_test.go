package day08

import (
	"fmt"
	"math/rand/v2"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 8

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
	// With the best variant, for inputs inside its contract (a non-empty password).
	partOneAll = partOne.With("best", PartOneBest)
	partTwoAll = partTwo.With("best", PartTwoBest)
)

func TestExample(t *testing.T) {
	partOneAll.Expect(t, aoc.Example(day, 0), "dceacbed")
	partTwoAll.Expect(t, aoc.Example(day, 0), "edebcaac")
}

func TestStepsOfTheExample(t *testing.T) {
	// The string after step 11 of the statement's walk-through.
	const grown = "abcdeacbedccaedebcaecdebcaaccdebcdeaccdebbedeaccdeacbedeaccdceacbedeacc"
	if got := grow("abcde", 0, len(grown)); got != grown {
		t.Errorf("grow = %q, want %q", got, grown)
	}
}

// The index maths against the simulation, for every position of a few seeds.
func TestLetterAtMatchesGrowing(t *testing.T) {
	for _, seed := range []string{"ab", "abc", "abcde", "zyxwvutsrqpo"} {
		grown := grow(seed, 0, 5000)
		for p := range len(grown) {
			a, l, c := letterAt(seed, p), letterAtLinear(seed, p), bestLetterAt(seed, p)
			if a != grown[p] || l != grown[p] || c != grown[p] {
				t.Fatalf("seed %q, position %d: letterAt %c, letterAtLinear %c, bestLetterAt %c, grown %c",
					seed, p, a, l, c, grown[p])
			}
		}
	}
}

func TestToleratesCRLFAndOrder(t *testing.T) {
	input := "\r\nPassword length: 8\r\nSeed: abcde\r\nPassword start: 60\r\n\r\n"
	partOneAll.Expect(t, input, "dceacbed")
	partTwoAll.Expect(t, input, "edebcaac")
}

func TestPasswordInTheSeed(t *testing.T) {
	input := "Seed: abcde\nPassword start: 2\nPassword length: 3\n"
	partOneAll.Expect(t, input, "bcd")
}

func TestEmptyPassword(t *testing.T) {
	input := "Seed: abcde\nPassword start: 1\nPassword length: 0\n"
	partOne.Expect(t, input, "")
	partTwo.Expect(t, input, "")
	// The best variant keeps the contract from before 2026-12-19: an empty password has no answer.
	aoctest.One("best", PartOneBest).ExpectErr(t, input, aoc.ErrNoAnswer)
	aoctest.One("best", PartTwoBest).ExpectErr(t, input, aoc.ErrNoAnswer)
}

// A one-letter seed grows to two letters and then stops: step 2 would need a third.
func TestOneLetterSeed(t *testing.T) {
	partOneAll.Expect(t, "Seed: x\nPassword start: 1\nPassword length: 2\n", "xx")
	partOneAll.Expect(t, "Seed: x\nPassword start: 2\nPassword length: 1\n", "x")
	partOneAll.ExpectErr(t, "Seed: x\nPassword start: 2\nPassword length: 2\n", aoc.ErrNoAnswer)
	partTwoAll.ExpectErr(t, "Seed: x\nPassword start: 1\nPassword length: 1\n", aoc.ErrNoAnswer)
}

// The binary search and the best variant's closed form (where the float square root needs its ±1
// correction) against the linear walk right around the block boundaries of large steps.
func TestBinarySearchAtBlockBoundaries(t *testing.T) {
	const seed = "abcdefg"
	for _, n := range []int{1_000_000, 3_141_593, 9_999_999, 14_142_136} {
		for _, dq := range []int{-1, 0, 1} {
			p := len(seed) + n*(n-1)/2 + dq
			a, l, c := letterAt(seed, p), letterAtLinear(seed, p), bestLetterAt(seed, p)
			if a != l || c != l {
				t.Errorf("position %d: letterAt %c, bestLetterAt %c, letterAtLinear %c", p, a, c, l)
			}
		}
	}
}

// Near the 2^60 limit, where the float square root is least precise, the closed form against
// the binary search (the linear walk would take too long there).
func TestBestClosedFormNearTheLimit(t *testing.T) {
	const seed = "abcdefg"
	for _, n := range []int{1_518_500_000, 1_234_567_891, 1_000_000_007} {
		for _, dq := range []int{-1, 0, 1} {
			p := len(seed) + n*(n-1)/2 + dq
			if p >= maxPosition {
				t.Fatalf("position %d is beyond the limit", p)
			}
			if a, c := letterAt(seed, p), bestLetterAt(seed, p); a != c {
				t.Errorf("position %d: letterAt %c, bestLetterAt %c", p, a, c)
			}
		}
	}
}

func TestRejectsMalformed(t *testing.T) {
	for _, input := range []string{
		"",
		"Seed: abcde\nPassword start: 60\n", // missing length
		"Seed: \nPassword start: 1\nPassword length: 3\n",             // empty seed
		"Seed: ab1\nPassword start: 1\nPassword length: 3\n",          // not a letter
		"Seed: abc\nPassword start: 0\nPassword length: 3\n",          // start is 1-based
		"Seed: abc\nPassword start: 1\nPassword length: -1\n",         // negative length
		"Seed: abc\nPassword start: x\nPassword length: 3\n",          // not a number
		"Seed: abc\nSeed: abc\nPassword start: 1\nPassword length: 3", // duplicate key
		"Seed: abc\nPassword begin: 1\nPassword length: 3\n",          // unknown key
		"Seed abc\nPassword start: 1\nPassword length: 3\n",           // no colon
	} {
		partOneAll.ExpectErr(t, input, aoc.ErrInput)
		partTwoAll.ExpectErr(t, input, aoc.ErrInput)
	}
}

// Well-formed but beyond what the solution represents: unsupported, not malformed.
func TestRefusesSizesBeyondTheLimits(t *testing.T) {
	for _, input := range []string{
		passwordInput("abc", maxPosition, 2), // ends beyond 2^60
		passwordInput("abc", 1, maxLength+1), // longer than 2^20
	} {
		partOneAll.ExpectErr(t, input, aoc.ErrUnsupported)
		partTwoAll.ExpectErr(t, input, aoc.ErrUnsupported)
	}
}

func TestNaiveRefusesToGrowHugeStrings(t *testing.T) {
	const start = 1_000_000_000_000
	input := passwordInput("ab", start, 2)
	aoctest.One("naive", PartOneNaive).ExpectErr(t, input, aoc.ErrUnsupported)
	// The optimised and best versions answer (the naive one abstains); the linear walk is the
	// reference.
	want := string([]byte{letterAtLinear("ab", start-1), letterAtLinear("ab", start)})
	partOneAll.Expect(t, input, want)
}

func passwordInput(seed string, start, length int) string {
	return fmt.Sprintf("Seed: %s\nPassword start: %d\nPassword length: %d\n", seed, start, length)
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 8))
	for i := range 300 {
		seed := make([]byte, 2+rng.IntN(10))
		for j := range seed {
			seed[j] = byte('a' + rng.IntN(26))
		}
		start := 1 + rng.IntN(5000)
		partOneAll.Agree(t, passwordInput(string(seed), start, 1+rng.IntN(20)))
		if i%30 == 0 { // the linear naive part two takes ~8 ms per letter at 10^14: short passwords
			partTwoAll.Agree(t, passwordInput(string(seed), start, 1+rng.IntN(3)))
		}
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
	aoctest.AnswerNamed(t, day, 1, "best", PartOneBest)
	aoctest.AnswerNamed(t, day, 2, "best", PartTwoBest)
}

func BenchmarkPartOne(b *testing.B) { partOneAll.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwoAll.Bench(b, aoc.BenchInput(day, 0)) }
