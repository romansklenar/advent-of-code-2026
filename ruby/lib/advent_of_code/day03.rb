# frozen_string_literal: true

module AdventOfCode
  # Day 3: Foggy Forest. A map of trees (`#`) and ground (`.`): count the squares that have a
  # tree in each of their four corners. Part one counts only grid-aligned squares, part two
  # squares at any rotation. Notes and measurements: docs/day03.md.
  module Day03
    TREE = "#".ord

    module_function

    def part_one(input) = count_squares(read_map(input), tilted: false)
    def part_two(input) = count_squares(read_map(input), tilted: true)

    # The rows of the map: blank lines, surrounding spaces and CRLF are skipped, every row must be
    # as long as the first and hold only trees and ground (ArgumentError otherwise). An empty map
    # has no squares: 0.
    def read_map(input)
      rows = input.split
      rows.each_with_index do |row, index|
        raise ArgumentError, "row #{index + 1} is not as long as row 1" unless row.size == rows.first.size
        raise ArgumentError, "row #{index + 1} holds more than # and ." unless row.count("^#.").zero?
      end
      rows
    end

    # Walking round a square, its sides as (right, down) steps are (r, d), (-d, r), (-r, -d) and
    # (d, -r): each one the previous turned by 90 degrees. Exactly one of the four has right >= 1
    # and down >= 0, so a square counted only from that side is counted exactly once. From the
    # side's first corner (row, col) the other three corners are
    #
    #   (row + down, col + right)   (row + right, col - down)   (row + right + down, col + right - down)
    #
    # so we pair every tree with every tree in a row at or below it, to its right, and look up
    # the other two corners. Grid-aligned squares are the ones with down = 0.
    def count_squares(rows, tilted:)
      trees_by_row = rows.map { |row| tree_columns(row) }

      trees_by_row.each_with_index.sum do |trees, row|
        trees.sum do |col|
          max_tilt = tilted ? [col, rows.size - 1 - row].min : 0 # more would leave the map
          (0..max_tilt).sum { |down| squares_from(rows, trees_by_row, row, col, down) }
        end
      end
    end

    # The squares whose distinguished side starts at the tree (row, col) and ends at a tree
    # in row `row + down`. Candidate ends come in column order, so the first one whose square
    # would leave the map at the bottom ends the search.
    def squares_from(rows, trees_by_row, row, col, down)
      count = 0
      trees_by_row[row + down].each do |end_col|
        right = end_col - col
        next if right < 1
        break if row + right + down >= rows.size

        count += 1 if tree?(rows, row + right, col - down) && tree?(rows, row + right + down, col + right - down)
      end
      count
    end

    # Jumping from tree to tree with `byteindex` lets C skip the ground: 7x faster than
    # testing every column, see docs/day03.md.
    def tree_columns(row)
      columns = []
      col = -1
      columns << col while (col = row.byteindex("#", col + 1))
      columns
    end

    # Off the map is no tree: a negative column (Ruby would count it from the row's end), a
    # column past the row's end or a row below the map.
    def tree?(rows, row, col) = col >= 0 && row < rows.size && rows[row].getbyte(col) == TREE

    # The best variant, the port's fastest (the `_fast` twins from before the shared reference,
    # about 2x faster in part two; docs/day03.md): the same search as `count_squares`, with
    # `while` loops instead of blocks.
    def part_one_best(input) = count_squares_best(read_map(input), tilted: false)
    def part_two_best(input) = count_squares_best(read_map(input), tilted: true)

    def count_squares_best(rows, tilted:)
      trees_by_row = rows.map { |row| tree_columns(row) }
      count = 0
      row = 0
      while row < rows.size
        trees = trees_by_row[row]
        index = 0
        while index < trees.size
          col = trees[index]
          max_tilt = tilted ? [col, rows.size - 1 - row].min : 0 # more would leave the map
          down = 0
          while down <= max_tilt
            count += squares_from_best(rows, trees_by_row[row + down], row, col, down)
            down += 1
          end
          index += 1
        end
        row += 1
      end
      count
    end

    # `squares_from` over the candidate ends `ends` (the trees of row `row + down`).
    def squares_from_best(rows, ends, row, col, down)
      count = 0
      index = 0
      while index < ends.size
        right = ends[index] - col
        index += 1
        next if right < 1
        break if row + right + down >= rows.size

        count += 1 if tree?(rows, row + right, col - down) && tree?(rows, row + right + down, col + right - down)
      end
      count
    end

    # The first straightforward versions: the trees as a set of [row, col] pairs.

    # Every tree as the top-left corner of every possible size.
    def part_one_naive(input)
      trees = tree_set(input)
      size = read_map(input).size
      trees.sum do |row, col|
        (1..size).count do |side|
          [[row, col + side], [row + side, col], [row + side, col + side]].all? { |corner| trees.include?(corner) }
        end
      end
    end

    # Every ordered pair of trees as a side, with the square always on the same side of it
    # (the side vector turned by 90 degrees); each square has four such sides.
    def part_two_naive(input)
      trees = tree_set(input)
      squares = trees.to_a.permutation(2).count do |(row, col), (end_row, end_col)|
        down = end_row - row
        right = end_col - col
        trees.include?([row + right, col - down]) && trees.include?([end_row + right, end_col - down])
      end
      squares / 4
    end

    def tree_set(input)
      read_map(input).each_with_index.flat_map do |line, row|
        line.each_char.with_index.filter_map { |cell, col| [row, col] if cell == "#" }
      end.to_set
    end
  end
end
