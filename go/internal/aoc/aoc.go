// Package aoc is the shared plumbing of the Go solutions: where the puzzle data lives, how to
// read inputs, examples and accepted answers, the error kinds every day uses and
// overflow-checked arithmetic.
//
// Every day is a package dayNN with PartOne(input string) (T, error) and PartTwo (the last day
// has only PartOne). They take the raw input text and return the answer: an int, or a string
// when the answer is not a number. A well-formed input without an answer returns ErrNoAnswer;
// a malformed one returns an error wrapping ErrInput; a well-formed one the solution does not
// handle returns an error wrapping ErrUnsupported (ErrOverflow for values beyond int64).
package aoc

import (
	"errors"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
)

var (
	// ErrNoAnswer: the input is well-formed but has no answer (e.g. fewer than three IDs on day 1).
	ErrNoAnswer = errors.New("no answer")
	// ErrInput: the input is malformed. Days wrap it with details via Inputf.
	ErrInput = errors.New("malformed input")
	// ErrUnsupported: a well-formed input this solution does not handle (a value beyond int64,
	// a search space a naive version refuses, a shape outside the solution's model). Never
	// returned on the real inputs; days wrap it via Unsupportedf.
	ErrUnsupported = errors.New("unsupported input")
	// ErrOverflow: a value (an answer or an intermediate) does not fit in an int.
	ErrOverflow = fmt.Errorf("%w: a value beyond int64", ErrUnsupported)
)

// Mul returns a·b and whether it fits in an int.
func Mul(a, b int) (int, bool) {
	if a == 0 || b == 0 {
		return 0, true
	}
	p := a * b
	return p, p/b == a && !(a == -1 && b == math.MinInt) && !(b == -1 && a == math.MinInt)
}

// Add returns a+b and whether it fits in an int.
func Add(a, b int) (int, bool) {
	s := a + b
	return s, (s > a) == (b > 0)
}

// Sub returns a−b and whether it fits in an int.
func Sub(a, b int) (int, bool) {
	d := a - b
	return d, (d < a) == (b > 0)
}

// Inputf returns an error wrapping ErrInput with a formatted message.
func Inputf(format string, args ...any) error {
	return fmt.Errorf("%w: %s", ErrInput, fmt.Sprintf(format, args...))
}

// Unsupportedf returns an error wrapping ErrUnsupported with a formatted message.
func Unsupportedf(format string, args ...any) error {
	return fmt.Errorf("%w: %s", ErrUnsupported, fmt.Sprintf(format, args...))
}

// DataDir is the shared data directory of the repository (../data seen from go/). It is found
// from this source file's location, so it works whatever directory `go test` or `go run` starts
// in; when that path is not usable (a -trimpath build), from the working directory upwards.
// AOC_DATA overrides it (e.g. to simulate a fresh clone without inputs). It panics when no
// directory with examples is found, so a misplaced data directory fails loudly instead of
// silently skipping the accepted-answers checks.
func DataDir() string {
	if dir := os.Getenv("AOC_DATA"); dir != "" {
		return dir
	}
	if _, file, _, ok := runtime.Caller(0); ok && filepath.IsAbs(file) {
		if dir := filepath.Join(filepath.Dir(file), "..", "..", "..", "data"); hasExamples(dir) {
			return dir
		}
	}
	if dir, err := os.Getwd(); err == nil {
		for ; ; dir = filepath.Dir(dir) {
			if hasExamples(filepath.Join(dir, "data")) {
				return filepath.Join(dir, "data")
			}
			if dir == filepath.Dir(dir) {
				break
			}
		}
	}
	panic("aoc: cannot find the data directory (data/examples); set AOC_DATA")
}

func hasExamples(dir string) bool {
	info, err := os.Stat(filepath.Join(dir, "examples"))
	return err == nil && info.IsDir()
}

// InputPath is data/inputs/NN.txt.
func InputPath(day int) string {
	return filepath.Join(DataDir(), "inputs", fmt.Sprintf("%02d.txt", day))
}

// Input returns the real puzzle input, and false when it has not been downloaded or is empty
// (inputs are gitignored, so CI has none).
func Input(day int) (string, bool) {
	data, err := os.ReadFile(InputPath(day))
	input := string(data)
	if err != nil || strings.TrimSpace(input) == "" {
		return "", false
	}
	return input, true
}

// Example returns data/examples/NN.txt, or NN-P.txt for the P-th extra example (part > 0).
// Examples are committed, so a missing one is a bug and panics.
func Example(day, part int) string {
	name := fmt.Sprintf("%02d.txt", day)
	if part > 0 {
		name = fmt.Sprintf("%02d-%d.txt", day, part)
	}
	data, err := os.ReadFile(filepath.Join(DataDir(), "examples", name))
	if err != nil {
		panic(err)
	}
	return string(data)
}

// BenchInput is what benchmarks and profiles run on: the real input when present, else the
// example (NN.txt, or NN-P.txt when examplePart > 0), e.g. in CI.
func BenchInput(day, examplePart int) string {
	if input, ok := Input(day); ok {
		return input
	}
	return Example(day, examplePart)
}

// Part identifies one puzzle part.
type Part struct{ Day, Part int }

// Answers reads the accepted answers from data/answers.txt (`NN P answer`, the answer is the
// rest of the line; `#` starts a comment). Empty when the file is missing.
func Answers() map[Part]string {
	answers := map[Part]string{}
	data, err := os.ReadFile(filepath.Join(DataDir(), "answers.txt"))
	if err != nil {
		return answers
	}
	for line := range strings.Lines(string(data)) {
		line = strings.TrimRight(line, "\r\n")
		if strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.SplitN(line, " ", 3)
		if len(fields) < 3 || strings.TrimSpace(fields[2]) == "" {
			continue // blank, or not written down yet
		}
		day, err1 := strconv.Atoi(fields[0])
		part, err2 := strconv.Atoi(fields[1])
		if err1 != nil || err2 != nil {
			continue
		}
		answers[Part{day, part}] = strings.TrimSpace(fields[2])
	}
	return answers
}
