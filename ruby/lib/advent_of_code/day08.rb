# frozen_string_literal: true

module AdventOfCode
  # Day 8: Word Pass. A short seed grows step by step: step n appends, reversed, the n letters
  # that start at the n-th letter. The password is a window of the grown text (start counted
  # from 1); part two moves the window 10**14 letters further. Notes and measurements:
  # docs/day08.md.
  #
  # Positions below count from 0. After the seed (s letters), step n = k + 1 appends block k:
  # k + 1 letters whose offset j holds a copy of position 2k - j. So any letter can be traced
  # back to the seed without building the text.
  module Day08
    Window = Struct.new(:seed, :start, :width)

    PART_TWO_SHIFT = 100_000_000_000_000
    INPUT = /Seed: (\w+)\s+Password start: ([1-9]\d*)\s+Password length: (\d+)/

    module_function

    def part_one(input) = password(parse(input))
    def part_two(input) = password(parse(input, shift: PART_TWO_SHIFT))

    # The first straightforward versions: part one builds the text, part two (where the text
    # would be 100 TB) traces every letter of the window back to the seed on its own.
    def part_one_naive(input)
      window = parse(input)
      grown(window.seed, window.start + window.width)&.slice(window.start, window.width)
    end

    def part_two_naive(input)
      window = parse(input, shift: PART_TWO_SHIFT)
      return unless traceable?(window)

      Array.new(window.width) { |i| letter_at(window.seed, window.start + i) }.join
    end

    # One pattern for the three lines; `\s+` between them also takes blank lines and CRLF.
    def parse(input, shift: 0)
      match = INPUT.match(input) or raise ArgumentError, "expected seed, password start (from 1) and length"
      seed, start, length = match.captures
      Window.new(seed, Integer(start, 10) - 1 + shift, Integer(length, 10))
    end

    def password(window)
      text(window.seed, window.start, window.width) if traceable?(window)
    end

    # A one-letter seed cannot take step 2 (it needs the 2nd and 3rd letters of a 2-letter text),
    # so only its first two letters exist. Every longer seed always has the letters a step needs.
    def traceable?(window) = window.seed.size > 1 || window.start + window.width <= 2

    # The `length` letters from `from` on, traced back run by run: a run that lies in one block
    # is the reversed copy of an equally long run further back, so it costs one block lookup
    # however long it is. 16 letters at 10**14 stay one run until the blocks get short.
    def text(seed, from, length)
      return +"" if length.zero?

      run = from < seed.size ? seed[from, length] : copied_run(seed, from, length)
      run.size == length ? run : run << text(seed, from + run.size, length - run.size)
    end

    # The part of the window that lies in the block of `from`: the reversed copy of the run
    # that block copied.
    def copied_run(seed, from, length)
      appended = from - seed.size
      block = block_of(appended)
      offset = appended - triangle(block)
      run = [block + 1 - offset, length].min
      text(seed, (2 * block) - offset - run + 1, run).reverse!
    end

    # One letter at a time: jump to the position it was copied from until we land in the seed.
    # Each jump takes roughly the square root, so even 10**14 needs only five or six.
    def letter_at(seed, position)
      while position >= seed.size
        appended = position - seed.size
        block = block_of(appended)
        position = (2 * block) - (appended - triangle(block))
      end
      seed[position]
    end

    # Block k starts after 1 + 2 + ... + k = triangle(k) appended letters, so the q-th appended
    # letter lies in the largest block k with triangle(k) <= q. That is (2k + 1)**2 <= 8q + 1,
    # which an integer square root solves exactly (and without allocating, unlike a [k, j] pair).
    def block_of(appended) = (Integer.sqrt((8 * appended) + 1) - 1) / 2
    def triangle(block) = block * (block + 1) / 2

    # The text grown until it has `size` letters (the naive part one), or nil if it cannot grow.
    def grown(seed, size)
      text = seed.dup
      step = 1
      until text.size >= size
        return if text.size < (2 * step) - 1 # step needs letters step - 1 .. 2 * step - 2

        text << text[step - 1, step].reverse
        step += 1
      end
      text
    end
  end
end
