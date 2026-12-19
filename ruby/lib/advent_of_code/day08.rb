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

    # Independent cross-checks: part one builds the text; part two (where the text would be
    # 100 TB) traces each letter too, but finds its block by an integer square root instead of
    # the binary search (docs/day08.md).
    def part_one_naive(input)
      window = parse(input)
      grown(window.seed, window.start + window.width)&.slice(window.start, window.width)
    end

    def part_two_naive(input) = password_by_root(parse(input, shift: PART_TWO_SHIFT))

    # The best variant, several times faster: `password` with the block from the integer square
    # root (`letter_by_root`) instead of the binary search. Part two is the naive part two, so the
    # reference is the best variant's independent check.
    def part_one_best(input) = password_by_root(parse(input))
    def part_two_best(input) = password_by_root(parse(input, shift: PART_TWO_SHIFT))

    def password_by_root(window)
      return unless traceable?(window)

      positions = window.start...(window.start + window.width)
      positions.map { |position| letter_by_root(window.seed, position) }.join
    end

    # One pattern for the three lines; `\s+` between them also takes blank lines and CRLF.
    def parse(input, shift: 0)
      match = INPUT.match(input) or raise ArgumentError, "expected seed, password start (from 1) and length"
      seed, start, length = match.captures
      Window.new(seed, Integer(start, 10) - 1 + shift, Integer(length, 10))
    end

    # Every letter of the window traced back to the seed on its own.
    def password(window)
      return unless traceable?(window)

      positions = window.start...(window.start + window.width)
      positions.map { |position| letter_at(window.seed, position) }.join
    end

    # A one-letter seed cannot take step 2 (it needs the 2nd and 3rd letters of a 2-letter text),
    # so only its first two letters exist. Every longer seed always has the letters a step needs.
    def traceable?(window) = window.seed.size > 1 || window.start + window.width <= 2

    # Jumps to the position a letter was copied from until it lands in the seed. Each jump
    # takes roughly the square root, so even 10**14 needs only five or six.
    def letter_at(seed, position)
      while position >= seed.size
        appended = position - seed.size
        block = block_of(appended)
        position = (2 * block) - (appended - triangle(block))
      end
      seed[position]
    end

    # Block k starts after 1 + 2 + ... + k = triangle(k) appended letters, so the q-th appended
    # letter lies in the largest block k with triangle(k) <= q: a binary search over k, the
    # shared reference (no square root, which not every port has exactly). The block number has
    # at most about half the bits of `appended` (k * k / 2 <= appended); capping the range there
    # keeps every triangle(k) the search tries within 64 bits for positions below 2**63, which
    # Spinel needs (it raises on Int64 overflow).
    def block_of(appended)
      (0..(1 << ((appended.bit_length / 2) + 1))).bsearch { |block| triangle(block + 1) > appended }
    end

    def triangle(block) = block * (block + 1) / 2

    # `letter_at` with the block from an integer square root: triangle(k) <= q is
    # (2k + 1)**2 <= 8q + 1, which `Integer.sqrt` solves exactly.
    def letter_by_root(seed, position)
      while position >= seed.size
        appended = position - seed.size
        block = (Integer.sqrt((8 * appended) + 1) - 1) / 2
        position = (2 * block) - (appended - triangle(block))
      end
      seed[position]
    end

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
