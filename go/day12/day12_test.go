package day12

import (
	"fmt"
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 12

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	// With the best variant, for inputs inside its narrower contract (every floor plan open in
	// the middle of each outer wall and nowhere else on it).
	partOneAll = partOne.With("best", PartOneBest)
)

// atDepth lists every version with n expansions instead of the puzzle's eight, the brute force
// (walking the expanded floor plan) first as the reference. Only small n fit the brute force.
func atDepth(n int) aoctest.Versions[int] {
	return aoctest.Versions[int]{
		aoctest.V("brute force", func(in string) (int, error) { return bruteForce(in, n) }),
		aoctest.V("naive", func(in string) (int, error) { return naive(in, n) }),
		aoctest.V("optimised", func(in string) (int, error) { return solve(in, n) }),
	}
}

// bestAtDepth is atDepth with the best variant last, for inputs inside its contract.
func bestAtDepth(n int) aoctest.Versions[int] {
	return atDepth(n).With("best", func(in string) (int, error) { return bestSolve(in, n) })
}

func TestExample(t *testing.T) {
	partOneAll.Expect(t, aoc.Example(day, 0), 19472200)
}

func TestExampleWithFewerExpansionsMatchesBruteForce(t *testing.T) {
	atDepth(0).Expect(t, aoc.Example(day, 0), 40) // the 25×25 floor plan of the puzzle text
	for n := 1; n <= 2; n++ {
		atDepth(n).Agree(t, aoc.Example(day, 0))
	}
}

func TestRealInputWithoutExpansionMatchesBruteForce(t *testing.T) {
	atDepth(0).Agree(t, aoctest.RealInput(t, day))
}

// room is one room of a hand-made schematic.
type room struct {
	name        byte
	plan, floor []string
}

func schematicText(rooms ...room) string {
	var b strings.Builder
	for _, r := range rooms {
		fmt.Fprintf(&b, "Room %q:\n\n%s\n\n%s\n\n", string(r.name),
			strings.Join(r.plan, "\n"), strings.Join(r.floor, "\n"))
	}
	return b.String()
}

func TestOneCellWorkshopIsCrossedInNoSteps(t *testing.T) {
	// The left column is the right column.
	input := schematicText(room{name: 'T', plan: []string{"T"}, floor: []string{"."}})
	partOneAll.Expect(t, input, 0)
	bestAtDepth(expansions).Expect(t, input, 0) // a 1×1 map even after eight expansions
}

func TestWalledOffCentreHasNoAnswer(t *testing.T) {
	input := schematicText(room{name: 'T', plan: []string{"TTT", "TTT", "TTT"},
		floor: []string{"#.#", ".#.", "#.#"}})
	partOneAll.ExpectErr(t, input, aoc.ErrNoAnswer)
	bestAtDepth(1).ExpectErr(t, input, aoc.ErrNoAnswer)
}

func TestStraightCorridor(t *testing.T) {
	// T is an east-west corridor; its recursive grid has Ts along the middle row and the closed
	// room x elsewhere. The path runs straight along the middle: 5^(n+2) - 1 steps.
	input := schematicText(
		room{name: 'T', plan: []string{"xxxxx", "xxxxx", "TTTTT", "xxxxx", "xxxxx"},
			floor: []string{"##.##", "#####", ".....", "#####", "##.##"}},
		room{name: 'x', plan: grid(5, func(int, int) byte { return 'x' }),
			floor: grid(5, func(r, c int) byte { return doorway(r, c, 5) })})
	partOneAll.Expect(t, input, 9765625-1) // 5^10 - 1
	bestAtDepth(0).Expect(t, input, 25-1)
	bestAtDepth(2).Expect(t, input, 625-1)
}

func TestToleratesBlankLinesWhitespaceAndCRLF(t *testing.T) {
	example := aoc.Example(day, 0)
	crlf := strings.ReplaceAll(strings.TrimSpace(example), "\n", "\r\n")
	partOneAll.Expect(t, "\n  \r\n"+crlf+"\r\n\r\n", 19472200)
	partOneAll.Expect(t, strings.ReplaceAll(example, "\n\n", "\n\n\n"), 19472200)
	partOneAll.Expect(t, "  "+strings.ReplaceAll(example, "\n", "  \n  "), 19472200)
	// The recursive grid may follow its header without a blank line.
	partOneAll.Expect(t, strings.ReplaceAll(example, ":\n\n", ":\n"), 19472200)
}

func TestRejectsMalformedInput(t *testing.T) {
	corridor := []string{"###", "...", "###"}
	plan := []string{"TTT", "TTT", "TTT"}
	for name, input := range map[string]string{
		"empty":          "",
		"no room T":      schematicText(room{name: 'U', plan: []string{"UUU", "UUU", "UUU"}, floor: corridor}),
		"undefined name": schematicText(room{name: 'T', plan: []string{"TTT", "TxT", "TTT"}, floor: corridor}),
		"defined twice": schematicText(room{name: 'T', plan: plan, floor: corridor},
			room{name: 'T', plan: plan, floor: corridor}),
		"not square":    schematicText(room{name: 'T', plan: []string{"TTT", "TT", "TTT"}, floor: corridor}),
		"sizes differ":  schematicText(room{name: 'T', plan: plan, floor: corridor}, room{name: 'U', plan: []string{"U"}, floor: []string{"."}}),
		"even side":     schematicText(room{name: 'T', plan: []string{"TT", "TT"}, floor: []string{"..", ".."}}),
		"odd cell":      schematicText(room{name: 'T', plan: plan, floor: []string{"#.#", ".o.", "#.#"}}),
		"bad header":    "Room T:\n\nT\n\n.\n",
		"missing floor": "Room \"T\":\n\nT\n",
	} {
		t.Run(name, func(t *testing.T) {
			partOneAll.ExpectErr(t, input, aoc.ErrInput)
			bestAtDepth(0).ExpectErr(t, input, aoc.ErrInput)
		})
	}
}

// closed is room x of side k: only its middle doorways are open, and they lead nowhere.
func closed(k int) room {
	return room{name: 'x', plan: grid(k, func(int, int) byte { return 'x' }),
		floor: grid(k, func(r, c int) byte { return doorway(r, c, k) })}
}

// framed is a plan of side k with T inside and on the middle row and column, and the closed
// room x on every other border position (as in the puzzle).
func framed(k int) []string {
	return grid(k, func(r, c int) byte {
		if (r == 0 || r == k-1 || c == 0 || c == k-1) && r != k/2 && c != k/2 {
			return 'x'
		}
		return 'T'
	})
}

func TestWalledMiddleDoorway(t *testing.T) {
	// The west and north doorways of T are walled: no way in from the left column.
	walled := schematicText(room{name: 'T', plan: framed(3), floor: []string{"###", "#..", "#.#"}}, closed(3))
	partOne.ExpectErr(t, walled, aoc.ErrNoAnswer)
	for n := range 2 {
		atDepth(n).Agree(t, walled)
	}
	// A corridor whose rooms have a walled north doorway still crosses.
	corridor := schematicText(room{name: 'T', plan: framed(3), floor: []string{"###", "...", "#.#"}}, closed(3))
	for n := range 3 {
		atDepth(n).Agree(t, corridor)
	}
	partOne.Agree(t, corridor)
}

func TestRefusesOpeningsOffTheMiddleThatConnect(t *testing.T) {
	for name, floor := range map[string][]string{
		"two openings":   {"#.#.#", "#...#", ".....", "#...#", "##.##"},
		"off the middle": {"#.###", "#...#", ".....", "#...#", "##.##"},
		"floor corner":   {"..###", "#...#", ".....", "#...#", "##.##"},
	} {
		t.Run(name, func(t *testing.T) {
			input := schematicText(room{name: 'T', plan: framed(5), floor: floor}, closed(5))
			partOne.ExpectErr(t, input, errSideDoor)
			aoctest.One("solve(·, 0)", func(in string) (int, error) { return solve(in, 0) }).
				ExpectErr(t, input, errSideDoor)
		})
	}
	// Openings off the middle that lead nowhere are harmless (the north doorway is walled).
	deadEnd := schematicText(room{name: 'T', plan: framed(5),
		floor: []string{"#.#.#", "#####", ".....", "#...#", "##.##"}}, closed(5))
	for n := range 2 {
		atDepth(n).Agree(t, deadEnd)
	}
	partOne.Agree(t, deadEnd)
}

// The best variant keeps the contract from before 2026-12-19: a floor plan must be open in the
// middle of each outer wall and nowhere else on it, whether or not the openings lead anywhere.
func TestBestRejectsFloorsOutsideItsContract(t *testing.T) {
	for name, floor := range map[string][]string{
		"walled middle":  {"#####", "#...#", "#....", "#...#", "##.##"},
		"two openings":   {"#.#.#", "#...#", ".....", "#...#", "##.##"},
		"off the middle": {"#.###", "#...#", ".....", "#...#", "##.##"},
		"floor corner":   {"..###", "#...#", ".....", "#...#", "##.##"},
		"dead end":       {"#.#.#", "#####", ".....", "#...#", "##.##"},
	} {
		t.Run(name, func(t *testing.T) {
			input := schematicText(room{name: 'T', plan: framed(5), floor: floor}, closed(5))
			aoctest.One("best", PartOneBest).ExpectErr(t, input, aoc.ErrInput)
		})
	}
}

func TestRejectsPassableSideDoorways(t *testing.T) {
	// Every doorway of T connects to every other, so the level-1 block of nine Ts can be crossed
	// through the off-middle doorways of its corner rooms too: four doorways per block no longer
	// describe it. The brute force still walks it.
	input := schematicText(room{name: 'T', plan: []string{"TTT", "TTT", "TTT"},
		floor: []string{"#.#", "...", "#.#"}})
	partOneAll.ExpectErr(t, input, errSideDoor)
	aoctest.One("solve(·, 0)", func(in string) (int, error) { return solve(in, 0) }).
		ExpectErr(t, input, errSideDoor)
	aoctest.One("bestSolve(·, 0)", func(in string) (int, error) { return bestSolve(in, 0) }).
		ExpectErr(t, input, errSideDoor)
	aoctest.One("bruteForce(·, 0)", func(in string) (int, error) { return bruteForce(in, 0) }).
		Expect(t, input, 8)
}

func TestBruteForceRefusesLargeFloorPlans(t *testing.T) {
	aoctest.One("bruteForce(·, 8)", func(in string) (int, error) { return bruteForce(in, expansions) }).
		ExpectErr(t, aoc.Example(day, 0), errTooLarge)
}

// randomSchematic is puzzle-like: odd side k, doorways in the middle (a few walled unless
// allOpen, which keeps the best variant's contract), room T among 2–5 rooms.
// Every off-middle border position of every recursive grid holds the closed room x (its
// doorways lead nowhere), so the four middle doorways describe every block, as in the puzzle.
func randomSchematic(rng *rand.Rand, k int, allOpen bool) string {
	names := []byte("Tabcd")[:1+rng.IntN(4)]
	rooms := []room{{name: 'x', plan: grid(k, func(int, int) byte { return 'x' }),
		floor: grid(k, func(r, c int) byte { return doorway(r, c, k) })}}
	open := 0.5 + 0.5*rng.Float64()
	for _, name := range names {
		plan := grid(k, func(r, c int) byte {
			if (r == 0 || r == k-1 || c == 0 || c == k-1) && r != k/2 && c != k/2 {
				return 'x'
			}
			if rng.IntN(8) == 0 {
				return 'x'
			}
			return names[rng.IntN(len(names))]
		})
		floor := grid(k, func(r, c int) byte {
			if r == 0 || r == k-1 || c == 0 || c == k-1 {
				if !allOpen && rng.IntN(10) == 0 {
					return '#' // now and then a walled middle doorway
				}
				return doorway(r, c, k)
			}
			if rng.Float64() < open {
				return '.'
			}
			return '#'
		})
		rooms = append(rooms, room{name: name, plan: plan, floor: floor})
	}
	rng.Shuffle(len(rooms), func(i, j int) { rooms[i], rooms[j] = rooms[j], rooms[i] })
	return schematicText(rooms...)
}

func doorway(r, c, k int) byte {
	if (r == 0 || r == k-1) && c == k/2 || (c == 0 || c == k-1) && r == k/2 {
		return '.'
	}
	return '#'
}

func grid(k int, cell func(r, c int) byte) []string {
	rows := make([]string, k)
	for r := range rows {
		row := make([]byte, k)
		for c := range row {
			row[c] = cell(r, c)
		}
		rows[r] = string(row)
	}
	return rows
}

func TestOptimisedMatchesNaiveAndBruteForceOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 12))
	outcomes := map[string]int{}
	for range 200 {
		k := []int{3, 5}[rng.IntN(2)]
		input := randomSchematic(rng, k, false)
		for n := range 3 {
			atDepth(n).Agree(t, input)
		}
		partOne.Agree(t, input)
		if _, err := PartOne(input); err == nil {
			outcomes["answer"]++
		} else {
			outcomes[err.Error()]++
		}
	}
	if outcomes["answer"] == 0 || outcomes[aoc.ErrNoAnswer.Error()] == 0 || len(outcomes) != 2 {
		t.Errorf("want answers and no-answer cases only, got %v", outcomes)
	}
}

func TestBestMatchesNaiveAndBruteForceOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 1212))
	for range 200 {
		k := []int{3, 5}[rng.IntN(2)]
		input := randomSchematic(rng, k, true)
		for n := range 3 {
			bestAtDepth(n).Agree(t, input)
		}
		partOneAll.Agree(t, input)
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.AnswerNamed(t, day, 1, "best", PartOneBest)
}

func BenchmarkPartOne(b *testing.B) { partOneAll.Bench(b, aoc.BenchInput(day, 0)) }

// BenchmarkNoExpansion races the brute force too, at the one size it manages on the real input.
func BenchmarkNoExpansion(b *testing.B) { atDepth(0).Bench(b, aoc.BenchInput(day, 0)) }
