// Command solve runs days on the real input and prints each answer with its time and whether it
// matches the accepted answer in data/answers.txt.
//
//	go run ./cmd/solve        # every day
//	go run ./cmd/solve 1 7    # days 1 and 7
//	go run ./cmd/solve -part 2 7   # only part two of day 7
//	go run ./cmd/solve -part 0     # nothing: start-up only (for cmd/cold)
package main

import (
	"errors"
	"flag"
	"fmt"
	"os"
	"strconv"
	"time"

	"github.com/romansklenar/advent-of-code-2026/go/day01"
	"github.com/romansklenar/advent-of-code-2026/go/day02"
	"github.com/romansklenar/advent-of-code-2026/go/day03"
	"github.com/romansklenar/advent-of-code-2026/go/day04"
	"github.com/romansklenar/advent-of-code-2026/go/day05"
	"github.com/romansklenar/advent-of-code-2026/go/day06"
	"github.com/romansklenar/advent-of-code-2026/go/day07"
	"github.com/romansklenar/advent-of-code-2026/go/day08"
	"github.com/romansklenar/advent-of-code-2026/go/day09"
	"github.com/romansklenar/advent-of-code-2026/go/day10"
	"github.com/romansklenar/advent-of-code-2026/go/day11"
	"github.com/romansklenar/advent-of-code-2026/go/day12"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

type solver func(string) (string, error)

// part turns a day's typed PartOne/PartTwo into a solver that prints its answer.
func part[T any](solve func(string) (T, error)) solver {
	return func(input string) (string, error) {
		answer, err := solve(input)
		return fmt.Sprint(answer), err
	}
}

// days lists every solved day's parts, indexed by day (the last day has only part one).
var days = [...][]solver{
	1:  {part(day01.PartOne), part(day01.PartTwo)},
	2:  {part(day02.PartOne), part(day02.PartTwo)},
	3:  {part(day03.PartOne), part(day03.PartTwo)},
	4:  {part(day04.PartOne), part(day04.PartTwo)},
	5:  {part(day05.PartOne), part(day05.PartTwo)},
	6:  {part(day06.PartOne), part(day06.PartTwo)},
	7:  {part(day07.PartOne), part(day07.PartTwo)},
	8:  {part(day08.PartOne), part(day08.PartTwo)},
	9:  {part(day09.PartOne), part(day09.PartTwo)},
	10: {part(day10.PartOne), part(day10.PartTwo)},
	11: {part(day11.PartOne), part(day11.PartTwo)},
	12: {part(day12.PartOne)},
}

func main() {
	only := flag.Int("part", -1, "solve only this part (0: none, to time start-up)")
	flag.Usage = func() {
		fmt.Fprintln(os.Stderr, "usage: solve [-part P] [day ...]   (no day: every solved day)")
	}
	flag.Parse()
	if *only == 0 {
		return
	}
	selected, err := selectDays(flag.Args())
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		flag.Usage()
		os.Exit(2)
	}

	answers := aoc.Answers()
	failed := false
	for _, day := range selected {
		input, ok := aoc.Input(day)
		if !ok {
			fmt.Printf("day %02d: %s is missing\n", day, aoc.InputPath(day))
			continue
		}
		for i, solve := range days[day] {
			number := i + 1
			if *only > 0 && number != *only {
				continue
			}
			start := time.Now()
			answer, err := solve(input)
			elapsed := time.Since(start)
			if err != nil {
				failed = true
				fmt.Printf("day %02d part %d: error: %v (%v)\n", day, number, err, elapsed)
				continue
			}
			status := "(no accepted answer yet)"
			if want, ok := answers[aoc.Part{Day: day, Part: number}]; ok {
				status = "✓ accepted"
				if want != answer {
					failed = true
					status = "✗ accepted answer is " + want
				}
			}
			fmt.Printf("day %02d part %d: %-20s %10v  %s\n", day, number, answer, elapsed.Round(time.Microsecond), status)
		}
	}
	if failed {
		os.Exit(1)
	}
}

func selectDays(args []string) ([]int, error) {
	if len(args) == 0 {
		var all []int
		for day, parts := range days {
			if parts != nil {
				all = append(all, day)
			}
		}
		return all, nil
	}
	var selected []int
	for _, arg := range args {
		day, err := strconv.Atoi(arg)
		if err != nil {
			return nil, fmt.Errorf("not a day: %q", arg)
		}
		if day < 0 || day >= len(days) || days[day] == nil {
			return nil, errors.New("day " + arg + " is not solved in Go yet")
		}
		selected = append(selected, day)
	}
	return selected, nil
}
