# frozen_string_literal: true

module AdventOfCode
  # Day 5: Rhythmic Factory. A microwave display starts at 0; each button appends digits,
  # multiplies, divides, replaces digits, rewrites the number in octal or deletes the last
  # digit. Sum every distinct number reachable in at most three presses (part one), then
  # every number reachable at all on a display that cannot show more than four digits
  # (part two). Notes and measurements: docs/day05.md.
  module Day05
    # Part two: the largest number the display can show.
    DISPLAY_LIMIT = 9_999

    # A parsed button. `a` and `b` are the numbers in the label, as in the puzzle's `[A->B]`
    # (strings for the general `:replace`). `[A]` also keeps `shift`, 10 to the number of A's
    # digits, so appending is `value * shift + a`: it keeps the leading zeros of `[05]`, and a
    # display showing 0 needs no special case (0 * shift + a is a).
    Button = Struct.new(:action, :a, :b, :shift) do
      def press(value)
        case action
        when :append then (value * shift) + a
        when :multiply then value * a
        when :divide then value / a
        when :replace_digit then replace_digit(value)
        when :replace then value.to_s.gsub(a, b).to_i
        when :octal then value.to_s(8).to_i
        end
      end

      # `[A->B]` with one-digit A and B, digit by digit from the right. Arithmetic beats
      # `to_s.tr.to_i` almost 5x because it allocates no strings, see docs/day05.md.
      def replace_digit(value)
        return value == a ? b : value if value < 10

        (replace_digit(value / 10) * 10) + replace_digit(value % 10)
      end
    end

    module_function

    def part_one(input) = reachable(buttons(input), presses: 3).sum
    def part_two(input) = reachable(buttons(input), limit: DISPLAY_LIMIT).sum

    # Every number the display can show, starting from 0: breadth-first, one press per round, so
    # only numbers new in the last round get pressed again. `presses` caps the rounds (nil: until
    # nothing new appears); `limit` is the largest number the display can show (nil: no limit).
    # Under a limit the numbers seen are an array of flags, which is faster than a Hash.
    def reachable(buttons, presses: nil, limit: nil)
      seen = limit ? Array.new(limit + 1, false) : {}
      seen[0] = true
      reached = [0]
      frontier = [0]
      round = 0
      until frontier.empty? || round == presses
        frontier = press_each(buttons, frontier, seen, limit)
        reached.concat(frontier)
        round += 1
      end
      reached
    end

    # Every button pressed on every number in `frontier`: the numbers not seen before, now marked.
    def press_each(buttons, frontier, seen, limit)
      pressed = []
      frontier.each do |value|
        buttons.each do |button|
          shown = button.press(value)
          shown = value if limit && shown > limit # a result that would not fit: nothing happens
          next if seen[shown]

          seen[shown] = true
          pressed << shown
        end
      end
      pressed
    end

    def buttons(input) = labels(input).filter_map { |label| button(label) }

    def labels(input) = input.scan(/\[([^\]]*)\]/).flatten

    def button(label)
      case label
      when "oct" then Button.new(:octal)
      when "bksp" then Button.new(:divide, 10)
      when /\A\d+\z/ then Button.new(:append, label.to_i, nil, 10**label.size)
      when /\A\*\d+\z/ then Button.new(:multiply, label[1..].to_i)
      when %r{\A/\d+\z} then divide_button(label[1..].to_i)
      when /\A\d+->\d+\z/ then replace_button(*label.split("->"))
      else raise ArgumentError, "unknown button [#{label}]"
      end
    end

    # nil for `[/0]`: dividing by zero is undefined, so that button does nothing.
    def divide_button(divisor)
      Button.new(:divide, divisor) unless divisor.zero?
    end

    def replace_button(from, to)
      if from.size == 1 && to.size == 1
        Button.new(:replace_digit, from.to_i, to.to_i)
      else
        Button.new(:replace, from, to)
      end
    end

    # The first straightforward version: try every sequence of up to three presses,
    # working on the labels and the display as text.
    def part_one_naive(input)
      button_labels = labels(input)
      (0..3).flat_map do |presses|
        button_labels.repeated_permutation(presses).map do |sequence|
          sequence.inject(0) { |value, label| press_label(label, value) }
        end
      end.uniq.sum
    end

    # Breadth-first until nothing new appears, dropping values wider than the display.
    def part_two_naive(input)
      button_labels = labels(input)
      reachable = [0]
      frontier = [0]
      until frontier.empty?
        pressed = frontier.product(button_labels).map { |value, label| press_label(label, value) }
        frontier = pressed.select { |value| value <= DISPLAY_LIMIT }.uniq - reachable
        reachable.concat(frontier)
      end
      reachable.sum
    end

    def press_label(label, value)
      case label
      when "oct" then value.to_s(8).to_i
      when "bksp" then value.to_s.chop.to_i
      when /\A\d+\z/ then "#{value}#{label}".to_i # "0" + "3" is "03", which is 3
      when /\A\*\d+\z/ then value * label.delete_prefix("*").to_i
      when %r{\A/\d+\z} then divide_label(value, label.delete_prefix("/").to_i)
      when /\A\d+->\d+\z/ then value.to_s.gsub(*label.split("->")).to_i
      else raise ArgumentError, "unknown button [#{label}]"
      end
    end

    def divide_label(value, divisor) = divisor.zero? ? value : value / divisor
  end
end
