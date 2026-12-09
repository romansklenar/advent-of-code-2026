# frozen_string_literal: true

module AdventOfCode
  # Day 5: Rhythmic Factory. A microwave display starts at 0; each button appends digits,
  # multiplies, divides, replaces digits, rewrites the number in octal or deletes the last
  # digit. Sum every distinct number reachable in at most three presses (part one), then
  # every number reachable at all on a display that cannot show more than four digits
  # (part two). Notes and measurements: docs/day05.md.
  module Day05
    # Part two: a press whose result would not fit on the display does nothing.
    DISPLAY_LIMIT = 9_999

    # A parsed button. `a` and `b` are the numbers in the label, as in the puzzle's `[A->B]`;
    # for `:append` `b` is the power of ten that shifts the display left by A's digits
    # (no special case for a display showing 0: 0 * b + A is A).
    Button = Struct.new(:action, :a, :b) do
      def press(value)
        case action
        when :append then (value * b) + a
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

    def part_one(input) = sum_reachable(buttons(input), presses: 3)
    def part_two(input) = sum_on_display(buttons(input))

    # Breadth-first, one press at a time: only values new in the last round get pressed again.
    def sum_reachable(buttons, presses:)
      seen = [0]
      frontier = [0]
      presses.times do
        frontier = frontier.flat_map { |value| buttons.map { |button| button.press(value) } }.uniq - seen
        seen.concat(frontier)
      end
      seen.sum
    end

    # Every value the display can show, depth-first: the order does not matter, only which
    # values are reachable. At most 10 000 states, so "seen" is an array of flags.
    def sum_on_display(buttons)
      seen = Array.new(DISPLAY_LIMIT + 1, false)
      seen[0] = true
      stack = [0]
      sum = 0
      while (value = stack.pop)
        buttons.each do |button|
          shown = button.press(value)
          next if shown > DISPLAY_LIMIT || seen[shown]

          seen[shown] = true
          sum += shown
          stack << shown
        end
      end
      sum
    end

    def buttons(input) = labels(input).filter_map { |label| button(label) }

    def labels(input) = input.scan(/\[([^\]]*)\]/).flatten

    def button(label)
      case label
      when "oct" then Button.new(:octal)
      when "bksp" then Button.new(:divide, 10)
      when /\A\d+\z/ then Button.new(:append, label.to_i, 10**label.size)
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
