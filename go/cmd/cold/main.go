// Command cold measures whole-process ("cold") run time: it starts a command several times and
// prints the median and the fastest wall-clock time, start-up included. It is how AoC solutions
// are really run, and the counterpart of Ruby's `rake spinel:cold`.
//
//	go build -o .cache/solve ./cmd/solve
//	go run ./cmd/cold -runs 20 .cache/solve -part 1 1
package main

import (
	"flag"
	"fmt"
	"os"
	"os/exec"
	"slices"
	"time"
)

func main() {
	runs := flag.Int("runs", 20, "how many times to run the command")
	flag.Usage = func() {
		fmt.Fprintln(os.Stderr, "usage: cold [-runs N] command [args...]")
	}
	flag.Parse()
	if flag.NArg() == 0 || *runs < 1 {
		flag.Usage()
		os.Exit(2)
	}

	times := make([]time.Duration, 0, *runs)
	for range *runs {
		cmd := exec.Command(flag.Arg(0), flag.Args()[1:]...)
		start := time.Now()
		if out, err := cmd.CombinedOutput(); err != nil {
			fmt.Fprintf(os.Stderr, "cold: %v\n%s", err, out)
			os.Exit(1)
		}
		times = append(times, time.Since(start))
	}
	slices.Sort(times)
	ms := func(d time.Duration) float64 { return float64(d.Microseconds()) / 1000 }
	fmt.Printf("median %.2f ms  min %.2f ms  (%d runs)\n", ms(times[len(times)/2]), ms(times[0]), *runs)
}
