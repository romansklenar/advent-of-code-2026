package day05

import (
	"math/rand/v2"
	"strconv"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 5

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
	// With the best variant, for inputs inside its narrower contract (canonical operands of one
	// to four digits, single-digit replacements, at least one button).
	partOneAll = partOne.With("best", PartOneBest)
	partTwoAll = partTwo.With("best", PartTwoBest)
)

func TestExample(t *testing.T) {
	partOneAll.Expect(t, aoc.Example(day, 0), 4268)
	partTwoAll.Expect(t, aoc.Example(day, 0), 35332647)
}

func TestSingleButtons(t *testing.T) {
	for _, c := range []struct {
		input    string
		one, two int
	}{
		{"[3]", 3 + 33 + 333, 3 + 33 + 333 + 3333}, // appending to 0 replaces the 0
		{"[0]", 0, 0},                           // 0 stays 0
		{"[*7]", 0, 0},                          // multiplying 0
		{"[bksp]", 0, 0},                        // backspace on a single digit gives 0
		{"[0->8]", 8, 8},                        // the display 0 holds the digit 0
		{"[12]", 12 + 1212 + 121212, 12 + 1212}, // multi-digit operand
		// 0, 9999, 99999999, 19998, 999999999999, 199999998, 199989999, 39996; part two: only
		// 9999, every longer result is a no-op.
		{"[9999] [*2]", 1000500059988, 9999},
	} {
		partOneAll.Expect(t, c.input, c.one)
		partTwoAll.Expect(t, c.input, c.two)
	}
}

func TestStatementButtons(t *testing.T) {
	// Values from the statement: 123 [oct] 173 [oct] 255; 101 [1->8] 808; 118 [/7] 16 [/7] 2;
	// 123 [*11] 1353; 26 [bksp] 2 [bksp] 0.
	for _, c := range []struct {
		btn       string
		from, out int
	}{
		{"[oct]", 123, 173}, {"[oct]", 173, 255}, {"[1->8]", 101, 808}, {"[/7]", 118, 16},
		{"[/7]", 16, 2}, {"[*11]", 123, 1353}, {"[bksp]", 26, 2}, {"[bksp]", 2, 0},
		{"[1->0]", 101, 0}, {"[3]", 0, 3}, {"[3]", 3, 33}, {"[0->8]", 0, 8},
		// Our rules beyond the statement: leading zeros of an appended number count, a
		// multi-digit replacement goes left to right without overlaps, leading zeros collapse.
		{"[05]", 3, 305}, {"[05]", 0, 5}, {"[1->0]", 112, 2}, {"[12->3]", 1212, 33},
		{"[11->2]", 111, 21}, {"[1->23]", 515, 5235},
	} {
		btn, err := parseButton(c.btn)
		if err != nil {
			t.Fatal(err)
		}
		if got, ok := press(btn, c.from); !ok || got != c.out {
			t.Errorf("press(%s, %d) = %d, %v; want %d", c.btn, c.from, got, ok, c.out)
		}
		if got, ok := pressString(btn, strconv.Itoa(c.from)); !ok || got != strconv.Itoa(c.out) {
			t.Errorf("pressString(%s, %d) = %s, %v; want %d", c.btn, c.from, got, ok, c.out)
		}
	}
}

// The best variant's arithmetic presses, on the statement's values (single-digit replacements).
func TestBestStatementButtons(t *testing.T) {
	for _, c := range []struct {
		btn       string
		from, out int
	}{
		{"[oct]", 123, 173}, {"[oct]", 173, 255}, {"[1->8]", 101, 808}, {"[/7]", 118, 16},
		{"[/7]", 16, 2}, {"[*11]", 123, 1353}, {"[bksp]", 26, 2}, {"[bksp]", 2, 0},
		{"[1->0]", 101, 0}, {"[3]", 0, 3}, {"[3]", 3, 33}, {"[0->8]", 0, 8}, {"[1->0]", 112, 2},
	} {
		btn, err := bestParseButton(c.btn)
		if err != nil {
			t.Fatal(err)
		}
		if got := bestPress(btn, c.from); got != c.out {
			t.Errorf("bestPress(%s, %d) = %d, want %d", c.btn, c.from, got, c.out)
		}
	}
}

func TestToleratesWhitespaceAndCRLF(t *testing.T) {
	input := "  [9] [*9]\r\n[/2] [1->9]\r\n[oct] [bksp]\r\n\r\n"
	partOneAll.Expect(t, input, 4268)
	partTwoAll.Expect(t, input, 35332647)
}

func TestNoButtonsReachOnlyZero(t *testing.T) {
	for _, input := range []string{"", "\n", " \r\n "} {
		partOne.Expect(t, input, 0)
		partTwo.Expect(t, input, 0)
		// The best variant keeps the contract from before 2026-12-19: no buttons, no answer.
		aoctest.One("best", PartOneBest).ExpectErr(t, input, aoc.ErrNoAnswer)
		aoctest.One("best", PartTwoBest).ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestRejectsMalformedButtons(t *testing.T) {
	for _, input := range []string{
		"[/0]", "[/000]", "[9", "9]", "[]", "[x]", "[*]", "[-3]", "[1->]", "[->1]", "[1-9]",
		"[1->x]", "[1->2->3]", "[*3x]", "[octal]", "[9] [*9] oops",
	} {
		partOneAll.ExpectErr(t, input, aoc.ErrInput)
		partTwoAll.ExpectErr(t, input, aoc.ErrInput)
	}
	// Outside the best variant's contract: a leading zero, more than four digits, a multi-digit
	// replacement.
	for _, input := range []string{"[07]", "[12345]", "[*12345]", "[12->3]", "[1->23]"} {
		aoctest.One("best", PartOneBest).ExpectErr(t, input, aoc.ErrInput)
		aoctest.One("best", PartTwoBest).ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestOverflow(t *testing.T) {
	// Part one has no display limit: a value beyond int64 is unsupported.
	partOne.ExpectErr(t, "[9999999] [*9999999]", aoc.ErrUnsupported)
	partOne.ExpectErr(t, "[999999999999] [oct]", aoc.ErrUnsupported)
	partOne.ExpectErr(t, "[9999999] [9->99]", aoc.ErrUnsupported)
	// Part two caps the display, so the same buttons do nothing there.
	partTwo.Expect(t, "[9999999] [*9999999]", 0)
	// A number in a button beyond int64 is unsupported in both parts.
	for _, input := range []string{"[*99999999999999999999]", "[0000000000000000000001]"} {
		partOne.ExpectErr(t, input, aoc.ErrUnsupported)
		partTwo.ExpectErr(t, input, aoc.ErrUnsupported)
	}
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 5))
	for range 200 {
		buttons := make([]string, 1+rng.IntN(7))
		for i := range buttons {
			buttons[i] = randomButton(rng)
		}
		input := strings.Join(buttons, " ")
		partOne.Agree(t, input)
		partTwo.Agree(t, input)
	}
}

// The best variant agrees with the others on random buttons inside its contract.
func TestBestMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 55))
	for range 200 {
		buttons := make([]string, 1+rng.IntN(7))
		for i := range buttons {
			buttons[i] = randomCanonicalButton(rng)
		}
		input := strings.Join(buttons, " ")
		partOneAll.Agree(t, input)
		partTwoAll.Agree(t, input)
	}
}

// randomCanonicalButton draws a button inside the best variant's contract (randomButton before
// the shared contract).
func randomCanonicalButton(rng *rand.Rand) string {
	operand := func() string { return strconv.Itoa(rng.IntN([]int{10, 100, 10000}[rng.IntN(3)])) }
	switch rng.IntN(6) {
	case 0:
		return "[" + operand() + "]"
	case 1:
		return "[*" + operand() + "]"
	case 2:
		return "[/" + strconv.Itoa(1+rng.IntN(20)) + "]"
	case 3:
		return "[" + strconv.Itoa(rng.IntN(10)) + "->" + strconv.Itoa(rng.IntN(10)) + "]"
	case 4:
		return "[oct]"
	default:
		return "[bksp]"
	}
}

func randomButton(rng *rand.Rand) string {
	operand := func() string { return strconv.Itoa(rng.IntN([]int{10, 100, 10000}[rng.IntN(3)])) }
	switch rng.IntN(6) {
	case 0:
		if rng.IntN(4) == 0 {
			return "[0" + operand() + "]" // a leading zero counts when appending
		}
		return "[" + operand() + "]"
	case 1:
		return "[*" + operand() + "]"
	case 2:
		return "[/" + strconv.Itoa(1+rng.IntN(20)) + "]"
	case 3:
		digits := func() string { return strconv.Itoa(rng.IntN([]int{10, 10, 100}[rng.IntN(3)])) }
		return "[" + digits() + "->" + digits() + "]"
	case 4:
		return "[oct]"
	default:
		return "[bksp]"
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
