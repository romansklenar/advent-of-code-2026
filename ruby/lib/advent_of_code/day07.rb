# frozen_string_literal: true

require_relative "limits"

module AdventOfCode
  # Day 7: Lava Flows. Every line places a named 2D location: at fixed coordinates, at an
  # offset from another location, or halfway between two others. Where is SHOVEL (part one),
  # where is X (part two)? A location can be described several times, even in a circle, and
  # X is only ever mentioned as somebody else's neighbour, so the lines are read as a system
  # of linear equations and solved by elimination. Notes and measurements: docs/day07.md.
  module Day07
    # One line as a linear equation: the sum of coefficient * position over `terms`
    # ({ name => coefficient }) equals `value`. A position is a Complex number x + y*i, so
    # one equation carries both coordinates and they are solved together.
    Equation = Struct.new(:terms, :value)

    # The three kinds of line, matched whole: anything else is an ArgumentError.
    AT = /\A(\w+) is at (-?\d+),(-?\d+)\z/
    OFFSET = /\A(\w+) is ([+-]?\d+),([+-]?\d+) from (\w+)\z/
    BETWEEN = /\A(\w+) is between (\w+) and (\w+)\z/

    module_function

    def part_one(input) = locate(input, :SHOVEL)
    def part_two(input) = locate(input, :X)

    # The first straightforward version: textbook Gauss-Jordan elimination of the whole system.
    def part_one_naive(input) = locate_naive(input, :SHOVEL)
    def part_two_naive(input) = locate_naive(input, :X)

    # Forward elimination, then back substitution only into the one row we read.
    def locate(input, name)
      rows = eliminate(equations(input)) or return
      row = rows[name] or return
      substitute_pivots(row, rows, name)
      coordinates(row.value) if row.terms.one?
    end

    def locate_naive(input, name)
      rows = eliminate_naive(equations(input)) or return
      row = rows[name]
      coordinates(row.value) if row&.terms&.one?
    end

    # Every coefficient and value stays a fraction of 64-bit integers, as in the other ports
    # (Rational here; Unsupported beyond that, docs/day07.md).
    def equations(input)
      input.each_line.map(&:strip).reject(&:empty?).map { |line| equation(line).tap { Int64.check_fraction(it.value) } }
    end

    # "A is at 1,2"  /  "B is +3,-4 from A"  /  "C is between A and B"
    def equation(line)
      if (at = AT.match(line))
        name, x, y = at.captures
        Equation.new(terms([name, 1]), Complex(x.to_i, y.to_i))
      elsif (offset = OFFSET.match(line))
        name, dx, dy, other = offset.captures
        Equation.new(terms([name, 1], [other, -1]), Complex(dx.to_i, dy.to_i))
      elsif (between = BETWEEN.match(line))
        name, first, second = between.captures
        Equation.new(terms([name, 2], [first, -1], [second, -1]), 0)
      else
        raise ArgumentError, "unknown line: #{line.inspect}"
      end
    end

    # Adds up coefficients per name, so "A is between A and B" becomes A - B = 0.
    # Symbols are cheaper hash keys than strings (no copy, no string hashing).
    def terms(*pairs)
      sum = Hash.new(0)
      pairs.each { |name, coefficient| sum[name.to_sym] += coefficient }
      sum.delete_if { |_, coefficient| coefficient.zero? }
    end

    # "x,y", or nil when a midpoint left the location between two grid points.
    def coordinates(position)
      x, y = position.rect
      "#{x.to_i},#{y.to_i}" if x.denominator == 1 && y.denominator == 1
    end

    # Forward elimination: { pivot => row }, every row with coefficient 1 at its pivot and
    # none of the pivots that existed when it was added. Nil when the lines contradict each
    # other, i.e. an equation reduces to 0 = something non-zero.
    def eliminate(equations)
      rows = {}
      equations.each do |row|
        substitute_pivots(row, rows)
        if row.terms.empty?
          return nil unless row.value.zero? # 0 = something non-zero
        else
          pivot = unit_pivot(row)
          normalise(row, pivot)
          rows[pivot] = row
        end
      end
      rows
    end

    # Prefers a name with coefficient ±1: dividing by it keeps Integers Integers.
    def unit_pivot(row) = (row.terms.find { |_, coefficient| coefficient.abs == 1 } || row.terms.first).first

    # Replaces every pivot in `row` except `own` with that pivot's row. A pivot row may itself
    # mention pivots added after it, so it is brought up to date first, in place: then one
    # pass is enough and the next reader of that row finds it done. Rows only ever mention
    # newer pivots, so this cannot go round in a circle. An explicit stack of rows waiting
    # for an update instead of recursion: a chain of stale rows can be thousands long.
    def substitute_pivots(row, rows, own = nil)
      stack = [[row, own]]
      until stack.empty?
        current, pivot = stack.last
        stale = current.terms.keys.find { |name| name != pivot && rows.key?(name) }
        if stale
          stack.push([rows[stale], stale]) # update that row first
        else
          stack.pop # `current` mentions free names only: substitute it where it was found
          cancel(stack.last.first, pivot, current) unless stack.empty?
        end
      end
    end

    # Gauss-Jordan: every new pivot is eliminated from all earlier rows straight away.
    def eliminate_naive(equations)
      rows = {}
      equations.each do |row|
        rows.each { |pivot, pivot_row| cancel(row, pivot, pivot_row) }
        if row.terms.empty?
          return nil unless row.value.zero? # 0 = something non-zero
        else
          pivot, coefficient = row.terms.first
          scale(row, 1r / coefficient)
          rows.each_value { |other| cancel(other, pivot, row) }
          rows[pivot] = row
        end
      end
      rows
    end

    # Subtracts the multiple of `pivot_row` (coefficient 1 at `pivot`) that removes `pivot` from `row`.
    def cancel(row, pivot, pivot_row)
      factor = row.terms.fetch(pivot, 0)
      return if factor.zero?

      terms = row.terms
      pivot_row.terms.each do |name, coefficient|
        sum = Int64.check_fraction(terms.fetch(name, 0) - (factor * coefficient))
        sum.zero? ? terms.delete(name) : terms[name] = sum
      end
      row.value = Int64.check_fraction(row.value - (factor * pivot_row.value))
    end

    def normalise(row, pivot)
      coefficient = row.terms[pivot]
      scale(row, coefficient.abs == 1 ? coefficient : 1r / coefficient) unless coefficient == 1
    end

    def scale(row, factor)
      row.terms.transform_values! { |coefficient| Int64.check_fraction(coefficient * factor) }
      row.value = Int64.check_fraction(row.value * factor)
    end
  end
end
