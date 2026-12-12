// Package day01 solves Day 1: Dusty Shed. The input is a list of container IDs, one per line:
// multiply the three most common IDs (part one), then the three least common ones (part two).
// Ties go to the smaller ID. Notes and measurements: docs/day01.md.
package day01

import (
	"cmp"
	"slices"
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne multiplies the three most common IDs.
func PartOne(input string) (int, error) { return productOfBest(input, mostCommon) }

// PartTwo multiplies the three least common IDs.
func PartTwo(input string) (int, error) { return productOfBest(input, leastCommon) }

// PartOneNaive is the first straightforward version: count, sort every ID, take three.
func PartOneNaive(input string) (int, error) { return naive(input, mostCommon) }

// PartTwoNaive is PartOneNaive's twin for the least common IDs.
func PartTwoNaive(input string) (int, error) { return naive(input, leastCommon) }

type idCount struct{ id, count int }

// A ranking order: negative when a ranks before b. Both break ties by the smaller ID.
type order func(a, b idCount) int

func mostCommon(a, b idCount) int {
	return cmp.Or(cmp.Compare(b.count, a.count), cmp.Compare(a.id, b.id))
}

func leastCommon(a, b idCount) int {
	return cmp.Or(cmp.Compare(a.count, b.count), cmp.Compare(a.id, b.id))
}

// productOfBest counts the IDs and keeps only the three best while it walks the counts: O(k)
// for k distinct IDs instead of sorting all of them. Most pairs are rejected by one comparison
// with the third best; a better one is added and the four are sorted and cut back to three.
func productOfBest(input string, before order) (int, error) {
	counts, err := tally(input)
	if err != nil {
		return 0, err
	}
	best := make([]idCount, 0, 4)
	for id, count := range counts {
		c := idCount{id, count}
		if len(best) == 3 && before(c, best[2]) >= 0 {
			continue // not better than the third best
		}
		best = append(best, c)
		slices.SortFunc(best, before)
		best = best[:min(len(best), 3)]
	}
	return product(best)
}

// tally counts how often each ID occurs. strings.Fields splits on any whitespace, so blank lines
// and \r\n need no special care; a word that is not an integer is malformed input.
func tally(input string) (map[int]int, error) {
	counts := map[int]int{}
	for field := range strings.FieldsSeq(input) {
		id, err := strconv.Atoi(field)
		if err != nil {
			return nil, aoc.Inputf("not an ID: %q", field)
		}
		counts[id]++
	}
	return counts, nil
}

// product multiplies the IDs of the ranked pairs; fewer than three distinct IDs have no answer.
func product(ranked []idCount) (int, error) {
	if len(ranked) < 3 {
		return 0, aoc.ErrNoAnswer
	}
	product := 1
	for _, r := range ranked[:3] {
		var ok bool
		if product, ok = aoc.Mul(product, r.id); !ok {
			return 0, aoc.ErrOverflow
		}
	}
	return product, nil
}

func naive(input string, before order) (int, error) {
	counts, err := tally(input)
	if err != nil {
		return 0, err
	}
	pairs := make([]idCount, 0, len(counts))
	for id, count := range counts {
		pairs = append(pairs, idCount{id, count})
	}
	slices.SortFunc(pairs, before)
	return product(pairs[:min(3, len(pairs))])
}
