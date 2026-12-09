# frozen_string_literal: true

module AdventOfCode
  # A tiny benchmark loop that runs the same way under CRuby and as a Spinel binary (no gems):
  # warm up, then time batches of calls for about a second and report the best batch's time
  # per call. The best batch is the least disturbed by the rest of the machine.
  # QUICK=1 only prints the answers (for checking CRuby and Spinel agree, and for timing a
  # whole cold run); ONLY=label runs just that one report (ONLY=none: none at all).
  module Runner
    BATCHES = 10
    SECONDS = 1.0

    module_function

    def report(label)
      return if ENV["ONLY"] && ENV["ONLY"] != label

      answer = yield
      return puts("#{label}: #{answer.inspect}") if ENV["QUICK"]

      per_batch = calls_per_batch(SECONDS / BATCHES) { yield }
      best = Array.new(BATCHES) { time { per_batch.times { yield } } }.min / per_batch
      puts "#{label}: #{answer.inspect} #{format_time(best)}"
    end

    # How many calls take about `seconds` (at least one); doubles as the warm-up.
    def calls_per_batch(seconds)
      calls = 1
      calls *= 2 while time { calls.times { yield } } < seconds
      calls
    end

    def time
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      yield
      Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    end

    def format_time(seconds)
      if seconds >= 1e-3 then format("%.3f ms", seconds * 1e3)
      else format("%.3f us", seconds * 1e6)
      end
    end
  end
end
