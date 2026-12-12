// Package day05 solves Day 5: Rhythmic Factory. A display starts at 0 and a set of unusual
// buttons edits it (append digits, multiply, divide, replace a digit, show in octal, backspace):
// the sum of the distinct values reachable in at most three presses (part one), and of every value
// reachable at all when the display holds at most four digits (part two). Notes and measurements:
// docs/day05.md.
package day05

import (
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// limit is the largest value the four-digit display of part two can show.
const limit = 9999

type kind uint8

const (
	appendDigits kind = iota // [A]
	multiply                 // [*A]
	divide                   // [/A]
	replace                  // [A->B], single digits
	octal                    // [oct]
	backspace                // [bksp]
)

// button is one parsed button: a is the operand (A), b the replacement digit of [A->B], width
// the number of digits of A (what appending shifts by).
type button struct {
	kind  kind
	a, b  int
	width int
}

// PartOne sums the distinct values reachable in at most three presses. It expands the reachable
// set one press at a time and deduplicates each level, so a value reached in several ways is
// expanded once (the naive version expands every sequence of presses).
func PartOne(input string) (int, error) {
	buttons, err := parse(input)
	if err != nil {
		return 0, err
	}
	seen := map[int]struct{}{0: {}}
	level := []int{0}
	for range 3 {
		var next []int
		for _, v := range level {
			for _, btn := range buttons {
				w := press(btn, v)
				if _, ok := seen[w]; !ok {
					seen[w] = struct{}{}
					next = append(next, w)
				}
			}
		}
		level = next
	}
	return sumKeys(seen), nil
}

// PartTwo sums every value reachable on the four-digit display: a breadth-first search over the
// 10,000 possible values with a fixed-size array as the visited set and arithmetic button
// operations (no strings).
func PartTwo(input string) (int, error) {
	buttons, err := parse(input)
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
			if w := press(btn, v); w <= limit && !seen[w] {
				seen[w] = true
				queue = append(queue, w)
			}
		}
	}
	return sum, nil
}

// PartOneNaive is the first straightforward version: try every sequence of up to three presses
// recursively, editing the display as a string, and collect the values in a set.
func PartOneNaive(input string) (int, error) {
	buttons, err := parse(input)
	if err != nil {
		return 0, err
	}
	seen := map[int]bool{}
	var walk func(display string, presses int)
	walk = func(display string, presses int) {
		seen[value(display)] = true
		if presses == 3 {
			return
		}
		for _, btn := range buttons {
			walk(pressString(btn, display), presses+1)
		}
	}
	walk("0", 0)
	return sumKeys(seen), nil
}

// PartTwoNaive is the first straightforward version of part two: a breadth-first search with a
// map as the visited set and the string operations of PartOneNaive; a result longer than four
// digits leaves the display unchanged.
func PartTwoNaive(input string) (int, error) {
	buttons, err := parse(input)
	if err != nil {
		return 0, err
	}
	seen := map[int]bool{0: true}
	queue := []string{"0"}
	for len(queue) > 0 {
		display := queue[0]
		queue = queue[1:]
		for _, btn := range buttons {
			next := pressString(btn, display)
			if len(next) > 4 || seen[value(next)] {
				continue
			}
			seen[value(next)] = true
			queue = append(queue, next)
		}
	}
	return sumKeys(seen), nil
}

// press applies a button to the value v with integer arithmetic.
func press(btn button, v int) int {
	switch btn.kind {
	case appendDigits:
		if v == 0 {
			return btn.a
		}
		return v*pow10[btn.width] + btn.a
	case multiply:
		return v * btn.a
	case divide:
		return v / btn.a
	case replace:
		return replaceDigit(v, btn.a, btn.b)
	case octal:
		return octalDigits(v)
	default: // backspace
		return v / 10
	}
}

var pow10 = [...]int{1, 10, 100, 1000, 10000}

// replaceDigit rewrites every decimal digit a of v as b; 0 shows the single digit 0.
func replaceDigit(v, a, b int) int {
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

// octalDigits reads the octal digits of v as a decimal number.
func octalDigits(v int) int {
	result, place := 0, 1
	for ; v > 0; v /= 8 {
		result += v % 8 * place
		place *= 10
	}
	return result
}

// pressString applies a button to the display as text; the result is again a canonical number
// (a replacement can produce leading zeros, which the display drops). Operands are canonical, so
// strconv.Itoa gives them back as written.
func pressString(btn button, display string) string {
	v := value(display)
	switch btn.kind {
	case appendDigits:
		if display == "0" {
			return strconv.Itoa(btn.a)
		}
		return display + strconv.Itoa(btn.a)
	case multiply:
		return strconv.Itoa(v * btn.a)
	case divide:
		return strconv.Itoa(v / btn.a)
	case replace:
		return strconv.Itoa(value(strings.ReplaceAll(display, strconv.Itoa(btn.a), strconv.Itoa(btn.b))))
	case octal:
		return strconv.FormatInt(int64(v), 8)
	default: // backspace
		if len(display) == 1 {
			return "0"
		}
		return display[:len(display)-1]
	}
}

// value parses a display that is known to hold only digits.
func value(display string) int {
	v, _ := strconv.Atoi(display)
	return v
}

// sumKeys sums the values of a set, whatever the map's value type.
func sumKeys[V any](set map[int]V) int {
	sum := 0
	for v := range set {
		sum += v
	}
	return sum
}

// parse reads the buttons, separated by whitespace. Operands are canonical numbers of one to four
// digits (the display's width); [A->B] replaces one digit with one digit. These bounds keep part
// one, which has no display limit, far inside int: three presses stay below 10^13.
func parse(input string) ([]button, error) {
	var buttons []button
	for field := range strings.FieldsSeq(input) {
		btn, err := parseButton(field)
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

func parseButton(field string) (button, error) {
	label, open := strings.CutPrefix(field, "[")
	label, closed := strings.CutSuffix(label, "]")
	if !open || !closed {
		return button{}, aoc.Inputf("not a button: %q", field)
	}
	switch {
	case label == "oct":
		return button{kind: octal}, nil
	case label == "bksp":
		return button{kind: backspace}, nil
	case strings.HasPrefix(label, "*"), strings.HasPrefix(label, "/"):
		a, err := operand(label[1:], field)
		if err != nil {
			return button{}, err
		}
		if label[0] == '*' {
			return button{kind: multiply, a: a}, nil
		}
		if a == 0 {
			return button{}, aoc.Inputf("division by zero: %q", field)
		}
		return button{kind: divide, a: a}, nil
	case strings.Contains(label, "->"):
		from, to, _ := strings.Cut(label, "->")
		if !isDigit(from) || !isDigit(to) {
			return button{}, aoc.Inputf("a replacement takes one digit each: %q", field)
		}
		return button{kind: replace, a: int(from[0] - '0'), b: int(to[0] - '0')}, nil
	default:
		a, err := operand(label, field)
		if err != nil {
			return button{}, err
		}
		return button{kind: appendDigits, a: a, width: len(label)}, nil
	}
}

// operand is a canonical number of one to four digits (no sign, no leading zero).
func operand(s, field string) (int, error) {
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

func isDigit(s string) bool { return len(s) == 1 && s[0] >= '0' && s[0] <= '9' }
