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
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 4268)
	partTwo.Expect(t, aoc.Example(day, 0), 35332647)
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
		partOne.Expect(t, c.input, c.one)
		partTwo.Expect(t, c.input, c.two)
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
	} {
		btn, err := parseButton(c.btn)
		if err != nil {
			t.Fatal(err)
		}
		if got := press(btn, c.from); got != c.out {
			t.Errorf("press(%s, %d) = %d, want %d", c.btn, c.from, got, c.out)
		}
		if got := pressString(btn, strconv.Itoa(c.from)); got != strconv.Itoa(c.out) {
			t.Errorf("pressString(%s, %d) = %s, want %d", c.btn, c.from, got, c.out)
		}
	}
}

func TestToleratesWhitespaceAndCRLF(t *testing.T) {
	input := "  [9] [*9]\r\n[/2] [1->9]\r\n[oct] [bksp]\r\n\r\n"
	partOne.Expect(t, input, 4268)
	partTwo.Expect(t, input, 35332647)
}

func TestNoButtons(t *testing.T) {
	for _, input := range []string{"", "\n", " \r\n "} {
		partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
		partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestRejectsMalformedButtons(t *testing.T) {
	for _, input := range []string{
		"[/0]", "[9", "9]", "[]", "[x]", "[*]", "[-3]", "[07]", "[12345]", "[12->3]", "[1->]",
		"[1->x]", "[octal]", "[9] [*9] oops",
	} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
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

func randomButton(rng *rand.Rand) string {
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

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 0)) }
