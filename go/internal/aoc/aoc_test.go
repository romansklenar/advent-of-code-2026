package aoc

import (
	"math"
	"math/big"
	"math/rand/v2"
	"testing"
)

// The checked operations must report "fits" exactly when the exact result is within int.
func TestCheckedArithmeticMatchesBigInt(t *testing.T) {
	edges := []int{0, 1, -1, 2, -2, 3037000499, 3037000500, -3037000500, math.MaxInt, math.MinInt, math.MaxInt - 1, math.MinInt + 1}
	rng := rand.New(rand.NewPCG(2026, 0))
	values := append([]int{}, edges...)
	for range 200 {
		values = append(values, int(rng.Uint64()), int(rng.Int64N(1<<32))-1<<31)
	}
	fits := func(z *big.Int) bool { return z.IsInt64() }
	for _, a := range values {
		for _, b := range values {
			A, B := big.NewInt(int64(a)), big.NewInt(int64(b))
			ops := []struct {
				name  string
				f     func(int, int) (int, bool)
				exact *big.Int
			}{
				{"Mul", Mul, new(big.Int).Mul(A, B)},
				{"Add", Add, new(big.Int).Add(A, B)},
				{"Sub", Sub, new(big.Int).Sub(A, B)},
			}
			for _, op := range ops {
				got, ok := op.f(a, b)
				if ok != fits(op.exact) || (ok && int64(got) != op.exact.Int64()) {
					t.Fatalf("%s(%d, %d) = %d, %v; exact %v", op.name, a, b, got, ok, op.exact)
				}
			}
		}
	}
}

func TestAnswersWithoutTheFileIsEmpty(t *testing.T) {
	dir := t.TempDir()
	t.Setenv("AOC_DATA", dir)
	if got := Answers(); len(got) != 0 {
		t.Errorf("Answers() without a file = %v, want empty", got)
	}
}
