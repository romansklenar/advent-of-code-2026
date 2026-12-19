package day05

import (
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// The best variant: the port's fastest solution, the optimised code from before the shared
// reference (docs/day05.md, "Best variant"). The same searches as PartOne and PartTwo, but with
// the narrower input contract of that time, which lets every press be unchecked arithmetic:
// operands are canonical numbers of one to four digits, [A->B] replaces one digit with one digit,
// and no buttons at all have no answer (aoc.ErrNoAnswer). These bounds keep part one far inside
// int: three presses stay below 10^13.

// bestButton is one parsed button: a is the operand (A), b the replacement digit of [A->B], width
// the number of digits of A (what appending shifts by).
type bestButton struct {
	kind  kind
	a, b  int
	width int
}

// PartOneBest sums the distinct values reachable in at most three presses, level by level with a
// set as PartOne, with unchecked arithmetic presses.
func PartOneBest(input string) (int, error) {
	buttons, err := bestParse(input)
	if err != nil {
		return 0, err
	}
	seen := map[int]struct{}{0: {}}
	level := []int{0}
	for range 3 {
		var next []int
		for _, v := range level {
			for _, btn := range buttons {
				w := bestPress(btn, v)
				if _, ok := seen[w]; !ok {
					seen[w] = struct{}{}
					next = append(next, w)
				}
			}
		}
		level = next
	}
	return bestSumKeys(seen), nil
}

// PartTwoBest sums every value reachable on the four-digit display: a breadth-first search over
// the 10,000 possible values with a fixed-size array as the visited set and arithmetic button
// operations (no strings).
func PartTwoBest(input string) (int, error) {
	buttons, err := bestParse(input)
	if err != nil {
		return 0, err
	}
	var seen [limit + 1]bool
	seen[0] = true
	queue := make([]int, 1, limit+1)
	sum := 0
	for i := 0; i < len(queue); i++ {
		v := queue[i]
		sum += v
		for _, btn := range buttons {
			if w := bestPress(btn, v); w <= limit && !seen[w] {
				seen[w] = true
				queue = append(queue, w)
			}
		}
	}
	return sum, nil
}

// bestPress applies a button to the value v with integer arithmetic.
func bestPress(btn bestButton, v int) int {
	switch btn.kind {
	case appendDigits:
		if v == 0 {
			return btn.a
		}
		return v*bestPow10[btn.width] + btn.a
	case multiply:
		return v * btn.a
	case divide:
		return v / btn.a
	case replace:
		return bestReplaceDigit(v, btn.a, btn.b)
	case octal:
		return bestOctalDigits(v)
	default: // backspace
		return v / 10
	}
}

var bestPow10 = [...]int{1, 10, 100, 1000, 10000}

// bestReplaceDigit rewrites every decimal digit a of v as b; 0 shows the single digit 0.
func bestReplaceDigit(v, a, b int) int {
	if v == 0 {
		if a == 0 {
			return b
		}
		return 0
	}
	result, place := 0, 1
	for ; v > 0; v /= 10 {
		d := v % 10
		if d == a {
			d = b
		}
		result += d * place
		place *= 10
	}
	return result
}

// bestOctalDigits reads the octal digits of v as a decimal number.
func bestOctalDigits(v int) int {
	result, place := 0, 1
	for ; v > 0; v /= 8 {
		result += v % 8 * place
		place *= 10
	}
	return result
}

// bestSumKeys sums the values of a set (no overflow within the parser's bounds).
func bestSumKeys(set map[int]struct{}) int {
	sum := 0
	for v := range set {
		sum += v
	}
	return sum
}

// bestParse reads the buttons, separated by whitespace. Operands are canonical numbers of one to
// four digits (the display's width); [A->B] replaces one digit with one digit.
func bestParse(input string) ([]bestButton, error) {
	var buttons []bestButton
	for field := range strings.FieldsSeq(input) {
		btn, err := bestParseButton(field)
		if err != nil {
			return nil, err
		}
		buttons = append(buttons, btn)
	}
	if len(buttons) == 0 {
		return nil, aoc.ErrNoAnswer // no buttons, no microwave
	}
	return buttons, nil
}

func bestParseButton(field string) (bestButton, error) {
	label, open := strings.CutPrefix(field, "[")
	label, closed := strings.CutSuffix(label, "]")
	if !open || !closed {
		return bestButton{}, aoc.Inputf("not a button: %q", field)
	}
	switch {
	case label == "oct":
		return bestButton{kind: octal}, nil
	case label == "bksp":
		return bestButton{kind: backspace}, nil
	case strings.HasPrefix(label, "*"), strings.HasPrefix(label, "/"):
		a, err := bestOperand(label[1:], field)
		if err != nil {
			return bestButton{}, err
		}
		if label[0] == '*' {
			return bestButton{kind: multiply, a: a}, nil
		}
		if a == 0 {
			return bestButton{}, aoc.Inputf("division by zero: %q", field)
		}
		return bestButton{kind: divide, a: a}, nil
	case strings.Contains(label, "->"):
		from, to, _ := strings.Cut(label, "->")
		if !bestIsDigit(from) || !bestIsDigit(to) {
			return bestButton{}, aoc.Inputf("a replacement takes one digit each: %q", field)
		}
		return bestButton{kind: replace, a: int(from[0] - '0'), b: int(to[0] - '0')}, nil
	default:
		a, err := bestOperand(label, field)
		if err != nil {
			return bestButton{}, err
		}
		return bestButton{kind: appendDigits, a: a, width: len(label)}, nil
	}
}

// bestOperand is a canonical number of one to four digits (no sign, no leading zero).
func bestOperand(s, field string) (int, error) {
	if len(s) == 0 || len(s) > 4 || (len(s) > 1 && s[0] == '0') {
		return 0, aoc.Inputf("bad operand in %q", field)
	}
	for i := range len(s) {
		if s[i] < '0' || s[i] > '9' {
			return 0, aoc.Inputf("bad operand in %q", field)
		}
	}
	v, _ := strconv.Atoi(s)
	return v, nil
}

func bestIsDigit(s string) bool { return len(s) == 1 && s[0] >= '0' && s[0] <= '9' }
