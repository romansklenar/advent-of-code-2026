package day10

import (
	"encoding/binary"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// The best variant of part two: the port's fastest solution, the optimised code from before the
// shared reference (docs/day10.md, "Best variant"). The same A* as PartTwo, plus two things the
// reference leaves out: robots with identical compartments are searched as one, and states of
// at most bestDenseBits bits keep their costs in a dense array instead of a map. Part one's best
// is the reference (PartOne).

// PartTwoBest is the product over the regions of the fewest broadcast moves.
func PartTwoBest(input string) (int, error) { return solve(input, bestBroadcastMoves) }

// bestDistinct drops robots whose compartments are identical (same shape seen from the robot,
// same shelters): such robots make the same moves, so one of them stands for all.
func bestDistinct(comps []compartment) []compartment {
	seen := map[string]bool{}
	var out []compartment
	for _, c := range comps {
		key := make([]byte, 0, 17*len(c.next))
		for i, n := range c.next {
			for _, to := range n {
				key = binary.LittleEndian.AppendUint32(key, uint32(to))
			}
			if c.shelter[i] {
				key = append(key, 1)
			} else {
				key = append(key, 0)
			}
		}
		if !seen[string(key)] {
			seen[string(key)] = true
			out = append(out, c)
		}
	}
	return out
}

// bestDenseBits: states of at most this many bits keep their costs in an array indexed by the
// state (2^22 int32 = 16 MB), larger ones in a map.
const bestDenseBits = 22

// bestCosts is the cheapest known number of broadcasts to each state: dense or sparse, never both.
type bestCosts struct {
	dense  []int32 // cost + 1, so that 0 means not seen
	sparse map[uint64]int32
}

func newBestCosts(width uint) *bestCosts {
	if width <= bestDenseBits {
		return &bestCosts{dense: make([]int32, 1<<width)}
	}
	return &bestCosts{sparse: map[uint64]int32{}}
}

func (b *bestCosts) get(s uint64) (cost int32, seen bool) {
	if b.dense != nil {
		return b.dense[s] - 1, b.dense[s] > 0
	}
	cost, seen = b.sparse[s]
	return cost, seen
}

func (b *bestCosts) set(s uint64, cost int32) {
	if b.dense != nil {
		b.dense[s] = cost + 1
	} else {
		b.sparse[s] = cost
	}
}

// bestBroadcastMoves is broadcastMoves on the distinct compartments, with bestCosts.
func bestBroadcastMoves(comps []compartment) (int, error) {
	comps = bestDistinct(comps)
	for _, c := range comps {
		if c.nearest < 0 {
			return 0, aoc.ErrNoAnswer
		}
	}
	if len(comps) == 0 {
		return 0, nil
	}
	l, width := packLayout(comps)
	if width > 64 {
		return 0, aoc.Unsupportedf("a state needs %d bits, more than a uint64", width)
	}
	return bestSearch(comps, l, newBestCosts(width), heuristicTerms(comps))
}

// bestSearch is search with the costs in bestCosts. f = g + h is a small integer, so the queue is
// a bucket per f (a stack: deeper states first among equal f). Every robot starts at its local
// cell 0, so the start is 0.
func bestSearch(comps []compartment, l layout, best *bestCosts, h heuristic) (int, error) {
	type entry struct {
		state uint64
		g     int32
	}
	var buckets [][]entry
	push := func(s uint64, g, f int32) {
		for int(f) >= len(buckets) {
			buckets = append(buckets, nil)
		}
		buckets[f] = append(buckets[f], entry{s, g})
	}
	pos, next := make([]int32, len(comps)), make([]int32, len(comps))
	h0 := h.estimate(pos)
	if h0 < 0 {
		return 0, aoc.ErrNoAnswer
	}
	best.set(0, 0)
	push(0, 0, h0)
	for f := 0; f < len(buckets); f++ {
		for len(buckets[f]) > 0 {
			e := buckets[f][len(buckets[f])-1]
			buckets[f] = buckets[f][:len(buckets[f])-1]
			if g, _ := best.get(e.state); g < e.g {
				continue // reached more cheaply since it was queued
			}
			if int32(f) == e.g { // h = f − g is 0: every robot stands on a shelter
				return int(e.g), nil
			}
			l.unpack(e.state, pos)
			for d := range 4 {
				for i, c := range comps {
					next[i] = c.next[pos[i]][d]
				}
				s := l.pack(next)
				if g, seen := best.get(s); !seen || e.g+1 < g {
					if hs := h.estimate(next); hs >= 0 {
						best.set(s, e.g+1)
						push(s, e.g+1, e.g+1+hs)
					}
				}
			}
		}
	}
	return 0, aoc.ErrNoAnswer
}
