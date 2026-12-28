package aoc.day12

import aoc.Day
import aoc.Part
import aoc.malformed
import aoc.noAnswer
import aoc.requireOnly
import aoc.timesExact
import aoc.unsupported

val day12 = Day(12, Part(naive = ::partOneNaive, reference = ::partOne, best = ::partOneBest))

internal const val EXPANSIONS = 8

internal const val WORKSHOP = 'T'
internal const val EMPTY = '.'
private const val WALL = '#'

fun partOneNaive(input: String): Long = fewestStepsOnTheMap(input, EXPANSIONS)

fun partOne(input: String): Long = fewestSteps(input, EXPANSIONS)

// Naive: draw the whole map and walk it. The number of expansions is a parameter for the tests: after eight of them
// only a workshop of a single cell is small enough.

private const val NAIVE_LIMIT = 4_000_000L

internal fun fewestStepsOnTheMap(input: String, expansions: Int): Long {
    val schematic = parse(input)
    var width = 1L
    repeat(expansions + 2) { width = width timesExact schematic.side.toLong() }
    if (width timesExact width > NAIVE_LIMIT) unsupported("the map is too large to draw")

    var map = listOf(WORKSHOP.toString())
    repeat(expansions + 1) { map = schematic.deploy(map) { it.recursive } }
    return walk(schematic.deploy(map) { it.mundane })
}

/** Replaces every room name on the [map] with a diagram of that room. */
private fun Schematic.deploy(map: List<String>, diagram: (Room) -> List<String>): List<String> = map.flatMap { names ->
    List(side) { row -> names.map { diagram(rooms.getValue(it))[row] }.joinToString("") }
}

/** Breadth-first from every empty space of the leftmost column at once. */
private fun walk(map: List<String>): Long {
    val width = map.size
    val seen = Array(width) { BooleanArray(width) }
    val queue = ArrayDeque<Position>()

    fun visit(row: Int, column: Int, steps: Long) {
        if (row !in 0..<width || column !in 0..<width || map[row][column] != EMPTY || seen[row][column]) return
        seen[row][column] = true
        queue += Position(row, column, steps)
    }

    for (row in 0..<width) visit(row, 0, 0)
    while (queue.isNotEmpty()) {
        val (row, column, steps) = queue.removeFirst()
        if (column == width - 1) return steps
        visit(row - 1, column, steps + 1)
        visit(row, column + 1, steps + 1)
        visit(row + 1, column, steps + 1)
        visit(row, column - 1, steps + 1)
    }
    noAnswer("no way across the workshop")
}

private data class Position(val row: Int, val column: Int, val steps: Long)

// Reference: a cell is a block of level 0, a mundane diagram filled with cells one of level 1, and a recursive diagram
// filled with blocks of one level is a block of the next.

internal fun fewestSteps(input: String, expansions: Int): Long {
    val schematic = parse(input)
    val (side, rooms) = schematic
    val doorways = Doorways(side)
    val levels = schematic.roomsByLevel(expansions)
    var blocks = levels.first().associateWithTo(HashMap()) { name ->
        doorways.block(rooms.getValue(name).mundane.cells { if (it == EMPTY) Block.EMPTY_SPACE else Block.WALL })
    }
    for (names in levels.drop(1)) {
        val inner = blocks
        blocks = names.associateWithTo(HashMap()) { name ->
            doorways.block(rooms.getValue(name).recursive.cells(inner::getValue))
        }
    }
    return answer(blocks.getValue(WORKSHOP).steps(WEST, EAST))
}

internal inline fun <T> List<String>.cells(transform: (Char) -> T): List<T> = flatMap { row -> row.map(transform) }

/** The rooms the workshop contains on each level, from the mundane rooms up to the workshop alone. */
internal fun Schematic.roomsByLevel(expansions: Int): List<Set<Char>> = generateSequence(setOf(WORKSHOP)) { names ->
    names.flatMapTo(HashSet()) { name -> rooms.getValue(name).recursive.cells { it } }
}.take(expansions + 2).toList().asReversed()

internal fun answer(steps: Long): Long = when (steps) {
    NO_WAY -> noAnswer("no way across the workshop")
    TOO_FAR -> unsupported("steps beyond Long")
    else -> steps
}

// The doors of a block, in the middle of its sides. Opposite doors differ by two.
internal const val NORTH = 0
internal const val EAST = 1
internal const val SOUTH = 2
internal const val WEST = 3
internal const val DOORS = 4

internal const val NO_WAY = -1L

/** Stands for every number of steps beyond [Long]. */
internal const val TOO_FAR = Long.MAX_VALUE

/**
 * The sum of two numbers of steps, [TOO_FAR] where it overflows. Not an error at once: the search also looks at
 * detours, and those must not refuse an input whose answer fits.
 */
internal fun addSteps(steps: Long, more: Long): Long = (steps + more).let { if (it < 0) TOO_FAR else it }

/** A square part of the map as seen from outside: the fewest steps from each of its four doors to each other one. */
private class Block(private val steps: LongArray) {
    /** The steps between two doors, or [NO_WAY]. */
    fun steps(from: Int, to: Int): Long = steps[from * DOORS + to]

    companion object {
        val EMPTY_SPACE = Block(LongArray(DOORS * DOORS))
        val WALL = Block(LongArray(DOORS * DOORS) { NO_WAY })
    }
}

/**
 * The doors of the side × side blocks that make up a larger one: door d of block b has the number 4b + d. This much
 * is the same for all blocks of a schematic.
 */
internal class Doorways(side: Int) {
    val count = side * side * DOORS

    /** The door on the other side of each doorway, or [OUTSIDE]. */
    val opposite = IntArray(count) { door ->
        val block = door / DOORS
        when (door % DOORS) {
            NORTH if block >= side -> door - side * DOORS + 2
            EAST if block % side < side - 1 -> door + DOORS + 2
            SOUTH if block < side * (side - 1) -> door + side * DOORS - 2
            WEST if block % side > 0 -> door - DOORS - 2
            else -> OUTSIDE
        }
    }

    /** The four doors that are the larger block's own. */
    val middle = run {
        val half = side / 2
        val blocks = listOf(half, half * side + side - 1, (side - 1) * side + half, half * side)
        IntArray(DOORS) { blocks[it] * DOORS + it }
    }

    /** The other doors on the border of the larger block. */
    val sideEntrances = (0..<count).filter { opposite[it] == OUTSIDE && it !in middle }

    companion object {
        const val OUTSIDE = -1
    }
}

/** The block made up of [inner] ones, row by row. */
private fun Doorways.block(inner: List<Block>): Block {
    refuseSideEntrances(inner)
    val steps = LongArray(DOORS * DOORS) { NO_WAY }
    // The way back is as long, so the fourth door needs no search.
    for (from in NORTH..<WEST) {
        val fewest = search(inner, middle[from])
        for (to in from + 1..WEST) {
            steps[from * DOORS + to] = fewest[middle[to]]
            steps[to * DOORS + from] = fewest[middle[to]]
        }
    }
    return Block(steps)
}

/**
 * Four doors describe a block only if no other opening on its border leads to one more opening. Dead ends are fine.
 * Puzzle inputs are like this, but nothing in the puzzle says so.
 */
private fun Doorways.refuseSideEntrances(inner: List<Block>) {
    val seen = BooleanArray(count)
    val open = ArrayDeque<Int>()
    for (entrance in sideEntrances) {
        seen[entrance] = true
        open += entrance
        while (open.isNotEmpty()) {
            val door = open.removeLast()
            if (opposite[door] == Doorways.OUTSIDE && door != entrance) unsupported("a room with a side entrance")
            forEachNeighbour(inner, door) { neighbour, _ ->
                if (!seen[neighbour]) {
                    seen[neighbour] = true
                    open += neighbour
                }
            }
        }
    }
}

/** Dijkstra: the fewest steps from [start] to every door, or [NO_WAY]. */
private fun Doorways.search(inner: List<Block>, start: Int): LongArray {
    val fewest = LongArray(count) { NO_WAY }
    val heap = DoorHeap()
    fewest[start] = 0
    heap.push(Reached(start, 0))
    while (true) {
        val (door, steps) = heap.pop() ?: return fewest
        if (steps > fewest[door]) continue
        forEachNeighbour(inner, door) { neighbour, distance ->
            val total = addSteps(steps, distance)
            if (fewest[neighbour] == NO_WAY || total < fewest[neighbour]) {
                fewest[neighbour] = total
                heap.push(Reached(neighbour, total))
            }
        }
    }
}

/** The door across the doorway, one step away, and the doors that can be reached through the same block. */
private inline fun Doorways.forEachNeighbour(
    inner: List<Block>,
    door: Int,
    action: (neighbour: Int, distance: Long) -> Unit,
) {
    if (opposite[door] != Doorways.OUTSIDE) action(opposite[door], 1)
    val from = door % DOORS
    val block = inner[door / DOORS]
    for (to in 0..<DOORS) {
        val distance = block.steps(from, to)
        if (to != from && distance != NO_WAY) action(door - from + to, distance)
    }
}

internal data class Reached(val door: Int, val steps: Long)

/** A binary heap, as the common standard library has no priority queue: the entry with the fewest steps comes first. */
internal class DoorHeap {
    // The children of entry i are at 2i + 1 and 2i + 2, and no entry has more steps than its children.
    private val entries = mutableListOf<Reached>()

    fun push(entry: Reached) {
        entries += entry
        var index = entries.lastIndex
        while (index > 0) {
            val parent = (index - 1) / 2
            if (entries[parent].steps <= entry.steps) break
            entries[index] = entries[parent]
            index = parent
        }
        entries[index] = entry
    }

    fun pop(): Reached? {
        val last = entries.removeLastOrNull() ?: return null
        val first = entries.firstOrNull() ?: return last
        // The last entry takes the free place at the top and sinks to where it belongs.
        var index = 0
        while (true) {
            var child = 2 * index + 1
            if (child + 1 < entries.size && entries[child + 1].steps < entries[child].steps) child++
            if (child >= entries.size || entries[child].steps >= last.steps) break
            entries[index] = entries[child]
            index = child
        }
        entries[index] = last
        return first
    }
}

/** Both diagrams of a room, row by row. */
internal class Room(val recursive: List<String>, val mundane: List<String>)

/** The rooms by name; every diagram has [side] rows and columns. */
internal data class Schematic(val side: Int, val rooms: Map<Char, Room>)

internal fun parse(input: String): Schematic {
    val lines = input.split('\n').map { line -> line.trim { it <= ' ' } }.filter { it.isNotEmpty() }
    if (lines.isEmpty()) noAnswer("no rooms")
    val side = lines.getOrNull(1)?.length ?: malformed("a room without diagrams")
    // Only an odd side has a middle for the door.
    if (side % 2 == 0) malformed("diagrams with an even side")

    val rooms = HashMap<Char, Room>()
    for (section in lines.chunked(1 + 2 * side)) {
        val name = roomName(section.first())
        val rows = section.drop(1)
        val areSquares = rows.size == 2 * side && rows.all { it.length == side }
        if (!areSquares) malformed("room $name: not two squares of side $side")
        val room = Room(recursive = rows.take(side), mundane = rows.drop(side))
        if (rooms.put(name, room) != null) malformed("room $name twice")
    }
    if (WORKSHOP !in rooms) malformed("no room $WORKSHOP")
    for (room in rooms.values) {
        if (room.recursive.any { row -> row.any { it !in rooms } }) malformed("an unknown room")
        room.mundane.forEach { it.requireOnly("$EMPTY$WALL") }
    }
    return Schematic(side, rooms)
}

private fun roomName(title: String): Char {
    val name = title.removeSurrounding("Room \"", "\":")
    // A title without the frame is longer than its name.
    return name.singleOrNull()?.takeIf { it in '!'..'~' && name != title }
        ?: malformed("not the title of a room: ${title.take(30)}")
}
