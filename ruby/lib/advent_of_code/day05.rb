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
    # (digit strings for `:replace`, which works on the decimal text). `[A]` also keeps `shift`,
    # 10 to the number of A's digits, so appending is `value * shift + a`: it keeps the leading
    # zeros of `[05]`, and a display showing 0 needs no special case (0 * shift + a is a).
    Button = Struct.new(:action, :a, :b, :shift) do
      def press(value)
        case action
        when :append then (value * shift) + a
        when :multiply then value * a
        when :divide then value / a
        when :replace then replace(value)
        when :octal then value.to_s(8).to_i
        end
      end

      # Every `a` in the decimal text becomes `b`, left to right, without overlaps; a value
      # without `a` stays as it is.
      def replace(value)
        text = value.to_s
        text.include?(a) ? text.gsub(a, b).to_i : value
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

    def buttons(input) = labels(input).map { |label| button(label) }

    # The buttons are separated by whitespace, each one `[label]`; anything else is malformed.
    def labels(input)
      input.split.map do |token|
        token[/\A\[(.+)\]\z/, 1] or raise ArgumentError, "not a button: #{token.inspect}"
      end
    end

    def button(label)
      case label
      when "oct" then Button.new(:octal)
      when "bksp" then Button.new(:divide, 10)
      when /\A\d+\z/ then Button.new(:append, number(label), nil, 10**label.size)
      when /\A\*\d+\z/ then Button.new(:multiply, number(label[1..]))
      when %r{\A/\d+\z} then divide_button(number(label[1..]))
      when /\A\d+->\d+\z/ then Button.new(:replace, *label.split("->"))
      else raise ArgumentError, "unknown button [#{label}]"
      end
    end

    def number(digits) = Integer(digits, 10)

    def divide_button(divisor)
      raise ArgumentError, "[/0]: division by zero" if divisor.zero?

      Button.new(:divide, divisor)
    end

    # The best variant, the port's fastest (the optimised code from before the shared reference):
    # the same search with today's parsing, but a one-digit `[A->B]` replaces arithmetically,
    # about 2x faster in part two.
    def part_one_best(input) = reachable(Best.buttons(input), presses: 3).sum
    def part_two_best(input) = reachable(Best.buttons(input), limit: DISPLAY_LIMIT).sum

    # The best variant's own button and parser, apart from the reference's.
    module Best
      # `Day05::Button` plus `:replace_digit`: `[A->B]` with one-digit A and B, a and b as numbers,
      # replaced digit by digit, arithmetically.
      Button = Struct.new(:action, :a, :b, :shift) do
        def press(value)
          case action
          when :append then (value * shift) + a
          when :multiply then value * a
          when :divide then value / a
          when :replace_digit then replace_digit(value)
          when :replace then replace(value)
          when :octal then value.to_s(8).to_i
          end
        end

        # Digit by digit from the right. Arithmetic beats `to_s.tr.to_i` almost 5x because it
        # allocates no strings, see docs/day05.md.
        def replace_digit(value)
          return value == a ? b : value if value < 10

          (replace_digit(value / 10) * 10) + replace_digit(value % 10)
        end

        def replace(value)
          text = value.to_s
          text.include?(a) ? text.gsub(a, b).to_i : value
        end
      end

      module_function

      def buttons(input)
        Day05.buttons(input).map do |button|
          if button.action == :replace && button.a.size == 1 && button.b.size == 1
            Button.new(:replace_digit, button.a.to_i, button.b.to_i)
          else
            Button.new(button.action, button.a, button.b, button.shift)
          end
        end
      end
    end

    # The first straightforward version: try every sequence of up to three presses,
    # working on the labels and the display as text.
    # `buttons` only for its checks, the same as the optimised version's.
    def part_one_naive(input)
      button_labels = labels(input).tap { buttons(input) }
      values = (0..3).flat_map do |presses|
        button_labels.repeated_permutation(presses).map do |sequence|
          sequence.inject(0) { |value, label| press_label(label, value) }
        end
      end
      values.uniq.sum
    end

    # Breadth-first until nothing new appears, dropping values wider than the display.
    def part_two_naive(input)
      button_labels = labels(input).tap { buttons(input) }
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
      when %r{\A/\d+\z} then value / label.delete_prefix("/").to_i
      when /\A\d+->\d+\z/ then value.to_s.gsub(*label.split("->")).to_i
      else raise ArgumentError, "unknown button [#{label}]"
      end
    end
  end
end
