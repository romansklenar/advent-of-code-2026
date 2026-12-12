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
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), "dceacbed")
	partTwo.Expect(t, aoc.Example(day, 0), "edebcaac")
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
			if a, l := letterAt(seed, p), letterAtLinear(seed, p); a != grown[p] || l != grown[p] {
				t.Fatalf("seed %q, position %d: letterAt %c, letterAtLinear %c, grown %c",
					seed, p, a, l, grown[p])
			}
		}
	}
}

func TestToleratesCRLFAndOrder(t *testing.T) {
	input := "\r\nPassword length: 8\r\nSeed: abcde\r\nPassword start: 60\r\n\r\n"
	partOne.Expect(t, input, "dceacbed")
	partTwo.Expect(t, input, "edebcaac")
}

func TestPasswordInTheSeed(t *testing.T) {
	input := "Seed: abcde\nPassword start: 2\nPassword length: 3\n"
	partOne.Expect(t, input, "bcd")
}

func TestEmptyPasswordHasNoAnswer(t *testing.T) {
	input := "Seed: abcde\nPassword start: 1\nPassword length: 0\n"
	partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
	partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
}

// A one-letter seed grows to two letters and then stops: step 2 would need a third.
func TestOneLetterSeed(t *testing.T) {
	partOne.Expect(t, "Seed: x\nPassword start: 1\nPassword length: 2\n", "xx")
	partOne.Expect(t, "Seed: x\nPassword start: 2\nPassword length: 1\n", "x")
	partOne.ExpectErr(t, "Seed: x\nPassword start: 2\nPassword length: 2\n", aoc.ErrNoAnswer)
	partTwo.ExpectErr(t, "Seed: x\nPassword start: 1\nPassword length: 1\n", aoc.ErrNoAnswer)
}

// The closed form against the linear walk right around the block boundaries of large steps, where
// the float square root needs its ±1 correction.
func TestClosedFormAtBlockBoundaries(t *testing.T) {
	const seed = "abcdefg"
	for _, n := range []int{1_000_000, 3_141_593, 9_999_999, 14_142_136} {
		for _, dq := range []int{-1, 0, 1} {
			p := len(seed) + n*(n-1)/2 + dq
			if a, l := letterAt(seed, p), letterAtLinear(seed, p); a != l {
				t.Errorf("position %d: letterAt %c, letterAtLinear %c", p, a, l)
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
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

// Well-formed but beyond what the solution represents: unsupported, not malformed.
func TestRefusesSizesBeyondTheLimits(t *testing.T) {
	for _, input := range []string{
		passwordInput("abc", maxPosition, 2), // ends beyond 2^60
		passwordInput("abc", 1, maxLength+1), // longer than 2^20
	} {
		partOne.ExpectErr(t, input, aoc.ErrUnsupported)
		partTwo.ExpectErr(t, input, aoc.ErrUnsupported)
	}
}

func TestNaiveRefusesToGrowHugeStrings(t *testing.T) {
	const start = 1_000_000_000_000
	input := passwordInput("ab", start, 2)
	aoctest.One("naive", PartOneNaive).ExpectErr(t, input, aoc.ErrUnsupported)
	// The optimised version answers (the naive one abstains); the linear walk is the reference.
	want := string([]byte{letterAtLinear("ab", start-1), letterAtLinear("ab", start)})
	partOne.Expect(t, input, want)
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
		partOne.Agree(t, passwordInput(string(seed), start, 1+rng.IntN(20)))
		if i%30 == 0 { // the linear naive part two takes ~8 ms per letter at 10^14: short passwords
			partTwo.Agree(t, passwordInput(string(seed), start, 1+rng.IntN(3)))
		}
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 0)) }
