package aoc.day12

import aoc.unsupported

// The blocks of the reference, but the search uses a queue in place of the heap and flat arrays in place of objects.

fun partOneBest(input: String): Long = fewestStepsByQueue(input, EXPANSIONS)

/** So many places of a table hold the steps between the doors of one block. */
private const val PAIRS = DOORS * DOORS

internal fun fewestStepsByQueue(input: String, expansions: Int): Long {
    val schematic = parse(input)
    val (side, rooms) = schematic
    // Plain hash maps: with the linked ones of associate and mapValues it was slower in every round.
    val numbers = rooms.keys.withIndex().associateTo(HashMap()) { (number, name) -> name to number }
    val recursive = rooms.mapValuesTo(HashMap()) { (_, room) -> room.recursive.cells(numbers::getValue).toIntArray() }
    val mundane = rooms.mapValuesTo(HashMap()) { (_, room) ->
        room.mundane.cells { if (it == EMPTY) 0 else 1 }.toIntArray()
    }

    val search = BlockSearch(Doorways(side))
    // Level 0 has two blocks: number 0 is empty space, number 1 a wall.
    var table = LongArray(2 * PAIRS) { if (it < PAIRS) 0 else NO_WAY }
    for ((index, names) in schematic.roomsByLevel(expansions).withIndex()) {
        val layouts = if (index == 0) mundane else recursive
        val larger = LongArray(rooms.size * PAIRS) { NO_WAY }
        for (name in names) search.measure(layouts.getValue(name), table, larger, numbers.getValue(name) * PAIRS)
        table = larger
    }
    return answer(table[numbers.getValue(WORKSHOP) * PAIRS + WEST * DOORS + EAST])
}

/**
 * Measures one block after another with the same buffers. A layout has the number of the block in each position, and
 * a table the steps between the doors of all blocks of a level.
 */
private class BlockSearch(private val doorways: Doorways) {
    private val count = doorways.count
    private val opposite = doorways.opposite
    private val fewest = LongArray(count)

    // Doors through which a path has just entered a block. None waits twice, so there is room for all.
    private val queue = IntArray(count)
    private val isWaiting = BooleanArray(count)

    /** Writes the steps between the doors of the block into [result], from the place [offset] on. */
    fun measure(layout: IntArray, table: LongArray, result: LongArray, offset: Int) {
        refuseSideEntrances(layout, table)
        for (from in NORTH..<WEST) {
            search(layout, table, doorways.middle[from])
            for (to in from + 1..WEST) {
                val steps = fewest[doorways.middle[to]]
                result[offset + from * DOORS + to] = steps
                result[offset + to * DOORS + from] = steps
            }
        }
    }

    private fun refuseSideEntrances(layout: IntArray, table: LongArray) {
        val seen = BooleanArray(count)
        for (entrance in doorways.sideEntrances) {
            var size = 0
            queue[size++] = entrance
            while (size > 0) {
                forEachExit(layout, table, queue[--size]) { exit, _ ->
                    val next = opposite[exit]
                    if (next == Doorways.OUTSIDE) {
                        if (exit != entrance) unsupported("a room with a side entrance")
                    } else if (!seen[next]) {
                        seen[next] = true
                        queue[size++] = next
                    }
                }
            }
        }
    }

    /**
     * Sets [fewest] for the doors that lead out of the larger block. A door waits again whenever a shorter way to it
     * turns up. That is rare here, as the rooms are mazes with few loops, and cheaper than keeping a heap in order.
     */
    private fun search(layout: IntArray, table: LongArray, start: Int) {
        fewest.fill(NO_WAY)
        fewest[start] = 0
        queue[0] = start
        var head = 0
        var size = 1
        while (size > 0) {
            val door = queue[head]
            head = (head + 1) % count
            size--
            isWaiting[door] = false
            val steps = fewest[door]
            forEachExit(layout, table, door) { exit, distance ->
                val next = opposite[exit]
                val isOutside = next == Doorways.OUTSIDE
                val reached = if (isOutside) exit else next
                val total = addSteps(steps, if (isOutside) distance else addSteps(distance, 1))
                if (fewest[reached] == NO_WAY || total < fewest[reached]) {
                    fewest[reached] = total
                    if (!isOutside && !isWaiting[reached]) {
                        isWaiting[reached] = true
                        queue[(head + size) % count] = reached
                        size++
                    }
                }
            }
        }
    }

    /** The other doors of the block that [door] belongs to, where there is a way. */
    private inline fun forEachExit(
        layout: IntArray,
        table: LongArray,
        door: Int,
        action: (exit: Int, distance: Long) -> Unit,
    ) {
        val from = door % DOORS
        val row = layout[door / DOORS] * PAIRS + from * DOORS
        for (to in 0..<DOORS) {
            val distance = table[row + to]
            if (to != from && distance != NO_WAY) action(door - from + to, distance)
        }
    }
}
