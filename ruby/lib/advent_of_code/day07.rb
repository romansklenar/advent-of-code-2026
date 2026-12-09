# frozen_string_literal: true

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

    def equations(input) = input.each_line.filter_map { |line| equation(line.split) }

    # "A is at 1,2"  /  "B is +3,-4 from A"  /  "C is between A and B"
    def equation(words)
      name, _is, how, *others = words
      case how
      when nil then nil
      when "at" then Equation.new(terms([name, 1]), point(others.first))
      when "between" then Equation.new(terms([name, 2], [others.first, -1], [others.last, -1]), 0)
      else Equation.new(terms([name, 1], [others.last, -1]), point(how))
      end
    end

    # Adds up coefficients per name, so "A is between A and B" becomes A - B = 0.
    # Symbols are cheaper hash keys than strings (no copy, no string hashing).
    def terms(*pairs)
      sum = Hash.new(0)
      pairs.each { |name, coefficient| sum[name.to_sym] += coefficient }
      sum.delete_if { |_, coefficient| coefficient.zero? }
    end

    def point(text)
      x, y = text.split(",")
      Complex(x.to_i, y.to_i)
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

    # Replaces every pivot in `row` except `own` with that pivot's row. Each pivot row is
    # brought up to date first, in place, so it holds only free names, one pass is enough
    # and the next reader of that row finds it done. The recursion is as deep as the longest
    # chain of stale rows: 7 on the real input; thousands would overflow (docs/day07.md).
    def substitute_pivots(row, rows, own = nil)
      row.terms.keys.each do |name| # rubocop:disable Style/HashEachMethods -- `cancel` edits the hash
        pivot_row = rows[name] unless name == own
        next unless pivot_row

        substitute_pivots(pivot_row, rows, name)
        cancel(row, name, pivot_row)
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
        sum = terms.fetch(name, 0) - (factor * coefficient)
        sum.zero? ? terms.delete(name) : terms[name] = sum
      end
      row.value -= factor * pivot_row.value
    end

    def normalise(row, pivot)
      coefficient = row.terms[pivot]
      scale(row, coefficient.abs == 1 ? coefficient : 1r / coefficient) unless coefficient == 1
    end

    def scale(row, factor)
      row.terms.transform_values! { |coefficient| coefficient * factor }
      row.value *= factor
    end
  end
end
