// Package day05 solves Day 5: Rhythmic Factory. A display starts at 0 and a set of unusual
// buttons edits it (append digits, multiply, divide, replace digits, show in octal, backspace):
// the sum of the distinct values reachable in at most three presses (part one), and of every value
// reachable at all when the display holds at most four digits (part two). Notes and measurements:
// docs/day05.md.
package day05

import (
	"math"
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
	replace                  // [A->B]
	octal                    // [oct]
	backspace                // [bksp]
)

// button is one parsed button. For [A], [*A] and [/A]: a is the operand and, for [A], shift is
// 10 to the number of digits written (leading zeros count). For [A->B]: from and to are the
// digits as written. text is the operand of [A] as written, for the naive string versions.
type button struct {
	kind     kind
	a, shift int
	from, to string
	text     string
}

// PartOne sums the distinct values reachable in at most three presses: a level-by-level search
// with a set, so a value reached in several ways is expanded once. Part one has no display
// limit: a press or a sum beyond int64 is aoc.ErrOverflow.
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
				w, ok := press(btn, v)
				if !ok {
					return 0, aoc.ErrOverflow
				}
				if _, dup := seen[w]; !dup {
					seen[w] = struct{}{}
					next = append(next, w)
				}
			}
		}
		level = next
	}
	return sumKeys(seen)
}

// PartTwo sums every value reachable on the four-digit display: a breadth-first search over the
// 10,000 possible values with a fixed-size array as the visited set (the puzzle bounds the
// domain). A press whose result does not fit the display (or int64) does nothing.
func PartTwo(input string) (int, error) {
	buttons, err := parse(input)
	if err != nil {
		return 0, err
	}
	var seen [limit + 1]bool
	seen[0] = true
	queue := make([]int, 1, limit+1) // starts with 0; every value enters at most once
	sum := 0                         // at most 10,000 values of at most 9,999: no overflow
	for i := 0; i < len(queue); i++ {
		v := queue[i]
		sum += v
		for _, btn := range buttons {
			if w, ok := press(btn, v); ok && w <= limit && !seen[w] {
				seen[w] = true
				queue = append(queue, w)
			}
		}
	}
	return sum, nil
}

// press applies a button to the value v; ok is false when the result does not fit an int.
func press(btn button, v int) (int, bool) {
	switch btn.kind {
	case appendDigits: // v·10^digits + A, so a displayed 0 is simply replaced
		w, ok := aoc.Mul(v, btn.shift)
		if !ok {
			return 0, false
		}
		return aoc.Add(w, btn.a)
	case multiply:
		return aoc.Mul(v, btn.a)
	case divide:
		return v / btn.a, true
	case replace:
		return replaceDigits(v, btn.from, btn.to)
	case octal:
		var buf [24]byte
		return digitsValue(strconv.AppendInt(buf[:0], int64(v), 8))
	default: // backspace
		return v / 10, true
	}
}

// replaceDigits replaces every occurrence of the digits from in v's decimal digits by to, left
// to right without overlaps, and reads the result as a number (leading zeros disappear).
func replaceDigits(v int, from, to string) (int, bool) {
	var buf, out [64]byte
	digits := strconv.AppendInt(buf[:0], int64(v), 10)
	replaced := out[:0]
	for i := 0; i < len(digits); {
		if digits[i] == from[0] && strings.HasPrefix(string(digits[i:]), from) { // from is never empty
			replaced = append(replaced, to...)
			i += len(from)
		} else {
			replaced = append(replaced, digits[i])
			i++
		}
	}
	return digitsValue(replaced)
}

// digitsValue is the number written by ASCII digits (leading zeros allowed); ok is false when it
// does not fit an int.
func digitsValue(digits []byte) (int, bool) {
	v := 0
	for _, d := range digits {
		digit := int(d - '0')
		if v > (math.MaxInt-digit)/10 {
			return 0, false
		}
		v = 10*v + digit
	}
	return v, true
}

// sumKeys sums the values of a set, whatever the map's value type; aoc.ErrOverflow beyond int64.
func sumKeys[V any](set map[int]V) (int, error) {
	sum, ok := 0, true
	for v := range set {
		if sum, ok = aoc.Add(sum, v); !ok {
			return 0, aoc.ErrOverflow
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
	var walk func(display string, presses int) error
	walk = func(display string, presses int) error {
		seen[value(display)] = true
		if presses == 3 {
			return nil
		}
		for _, btn := range buttons {
			next, ok := pressString(btn, display)
			if !ok {
				return aoc.ErrOverflow
			}
			if err := walk(next, presses+1); err != nil {
				return err
			}
		}
		return nil
	}
	if err := walk("0", 0); err != nil {
		return 0, err
	}
	return sumKeys(seen)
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
			next, ok := pressString(btn, display)
			if !ok || len(next) > 4 || seen[value(next)] {
				continue
			}
			seen[value(next)] = true
			queue = append(queue, next)
		}
	}
	return sumKeys(seen)
}

// pressString applies a button to the display as text (the naive versions); the result is again a
// canonical number without leading zeros. ok is false when it does not fit an int.
func pressString(btn button, display string) (string, bool) {
	v := value(display)
	var next string
	switch btn.kind {
	case appendDigits:
		next = display + btn.text
	case multiply:
		w, ok := aoc.Mul(v, btn.a)
		if !ok {
			return "", false
		}
		next = strconv.Itoa(w)
	case divide:
		next = strconv.Itoa(v / btn.a)
	case replace:
		next = strings.ReplaceAll(display, btn.from, btn.to)
	case octal:
		next = strconv.FormatInt(int64(v), 8)
	default: // backspace
		next = display[:len(display)-1]
	}
	next = strings.TrimLeft(next, "0")
	if next == "" {
		return "0", true
	}
	if _, err := strconv.Atoi(next); err != nil {
		return "", false // beyond int64
	}
	return next, true
}

// value parses a canonical display that is known to fit an int.
func value(display string) int {
	v, _ := strconv.Atoi(display)
	return v
}

// parse reads the buttons, separated by whitespace (none: only 0 is reachable). A number beyond
// int64 in a button is aoc.ErrUnsupported; [/0] and any unknown token are malformed.
func parse(input string) ([]button, error) {
	var buttons []button
	for field := range strings.FieldsSeq(input) {
		btn, err := parseButton(field)
		if err != nil {
			return nil, err
		}
		buttons = append(buttons, btn)
	}
	return buttons, nil
}

func parseButton(field string) (button, error) {
	label, open := strings.CutPrefix(field, "[")
	label, closed := strings.CutSuffix(label, "]")
	if !open || !closed || label == "" {
		return button{}, aoc.Inputf("not a button: %q", field)
	}
	switch {
	case label == "oct":
		return button{kind: octal}, nil
	case label == "bksp":
		return button{kind: backspace}, nil
	case strings.Contains(label, "->"):
		from, to, _ := strings.Cut(label, "->")
		if !isDigits(from) || !isDigits(to) {
			return button{}, aoc.Inputf("not a button: %q", field)
		}
		return button{kind: replace, from: from, to: to}, nil
	case label[0] == '*' || label[0] == '/':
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
	default:
		a, err := operand(label, field)
		if err != nil {
			return button{}, err
		}
		shift, ok := 1, true
		for range len(label) {
			if shift, ok = aoc.Mul(shift, 10); !ok {
				return button{}, aoc.Unsupportedf("a number beyond int64: %q", field)
			}
		}
		return button{kind: appendDigits, a: a, shift: shift, text: label}, nil
	}
}

// operand is a run of decimal digits (leading zeros allowed) that fits an int.
func operand(s, field string) (int, error) {
	if !isDigits(s) {
		return 0, aoc.Inputf("not a button: %q", field)
	}
	v, ok := digitsValue([]byte(s))
	if !ok {
		return 0, aoc.Unsupportedf("a number beyond int64: %q", field)
	}
	return v, nil
}

// isDigits reports whether s is a non-empty run of ASCII digits.
func isDigits(s string) bool {
	if s == "" {
		return false
	}
	for i := range len(s) {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return true
}
