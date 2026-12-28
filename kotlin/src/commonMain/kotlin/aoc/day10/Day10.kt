package aoc.day10

import aoc.Day
import aoc.Part
import aoc.noAnswer
import aoc.requireOnly
import aoc.timesExact
import aoc.unsupported

val day10 = Day(
    10,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo, best = ::partTwoBest),
)

private const val CRYSTAL = '#'
private const val ROBOT = '@'
private const val SHELTER = 'S'

/** The naive search refuses an input that could make it store more robot positions than this. */
private const val NAIVE_LIMIT = 500_000L

/** The search stores at most this many joint positions for a whole input. */
internal const val POSITION_LIMIT = 1 shl 22

/** A larger table of a pair of robots costs more than the search it saves. */
private const val PAIR_LIMIT = 4_096L

internal const val UNREACHABLE = Int.MAX_VALUE

fun partOneNaive(input: String): Long = searchPlainly(input, NAIVE_LIMIT) { region, robots ->
    robots.indices.flatMap { moving ->
        Direction.entries.map { direction ->
            robots.mapIndexed { robot, tile -> if (robot == moving) region.step(tile, direction) else tile }
        }
    }
}

fun partTwoNaive(input: String, limit: Long = NAIVE_LIMIT): Long = searchPlainly(input, limit) { region, robots ->
    Direction.entries.map { direction -> robots.map { region.step(it, direction) } }
}

fun partOne(input: String): Long = parse(input).productOf { region ->
    region.compartments.sumOf { it.nearestShelter.toLong() }
}

fun partTwo(input: String, limit: Int = POSITION_LIMIT): Long = searchBroadcasts(input, limit) { HashedPositions() }

/** [newTable] makes the table for the joint positions of a region, given how many bits they have. */
internal fun searchBroadcasts(input: String, limit: Int, newTable: (Int) -> PositionTable): Long {
    // One budget for all the regions, so that many small ones cannot get around it.
    val budget = Budget(limit)
    return parse(input).productOf { region ->
        BroadcastSearch(region.compartments, newTable, budget).fewestInstructions().toLong()
    }
}

private fun List<Region>.productOf(fewestInstructions: (Region) -> Long): Long = fold(1L) { product, region ->
    if (region.compartments.any { it.nearestShelter < 0 }) noAnswer("a robot without a shelter")
    product timesExact fewestInstructions(region)
}

/** Breadth first over the tiles of all robots together; [next] lists where one instruction can lead. */
private fun searchPlainly(input: String, limit: Long, next: (Region, List<Tile>) -> List<List<Tile>>): Long {
    val regions = parse(input)
    var left = limit
    for (region in regions) {
        left -= region.positionsUpTo(limit)
        if (left < 0) unsupported("too many positions for the naive search")
    }
    return regions.productOf { region ->
        val seen = hashSetOf(region.robots)
        var frontier = listOf(region.robots)
        var instructions = 0L
        while (frontier.none { robots -> robots.all { region[it] == SHELTER } }) {
            frontier = frontier.flatMap { next(region, it) }.filter(seen::add)
            if (frontier.isEmpty()) noAnswer("the robots cannot all be in shelters at once")
            instructions++
        }
        instructions
    }
}

/** The robots times the ways to place them, each in its compartment; some number above [limit] if it is more. */
private fun Region.positionsUpTo(limit: Long): Long = compartments.fold(robots.size.toLong()) { product, compartment ->
    if (product > limit) product else product * compartment.size
}

private data class Tile(val row: Int, val column: Int)

/** Opposite directions are neighbours: their ordinals differ in the lowest bit only. */
private enum class Direction(val rows: Int, val columns: Int) { UP(-1, 0), DOWN(1, 0), LEFT(0, -1), RIGHT(0, 1) }

/** The map of a region. Everything outside its rows, which may differ in length, counts as crystal. */
private class Region(private val rows: List<String>) {
    val robots: List<Tile> = rows.flatMapIndexed { row, line ->
        line.indices.filter { line[it] == ROBOT }.map { Tile(row, it) }
    }

    /** One for every robot, in the same order. */
    val compartments: List<Compartment>

    init {
        val numbers = rows.map { IntArray(it.length) { -1 } }
        compartments = robots.map { explore(it, numbers) }
    }

    operator fun get(tile: Tile): Char = rows.getOrNull(tile.row)?.getOrNull(tile.column) ?: CRYSTAL

    fun step(from: Tile, direction: Direction): Tile {
        val to = Tile(from.row + direction.rows, from.column + direction.columns)
        return if (this[to] == CRYSTAL) from else to
    }

    /** Numbers the tiles that [robot] can reach, nearest first, and notes the numbers in [numbers]. */
    private fun explore(robot: Tile, numbers: List<IntArray>): Compartment {
        val tiles = mutableListOf(robot)
        val distances = mutableListOf(0)
        numbers[robot.row][robot.column] = 0
        var current = 0
        while (current < tiles.size) {
            for (direction in Direction.entries) {
                val next = step(tiles[current], direction)
                if (numbers[next.row][next.column] >= 0) continue
                if (this[next] == ROBOT) unsupported("two robots in one compartment")
                numbers[next.row][next.column] = tiles.size
                tiles += next
                distances += distances[current] + 1
            }
            current++
        }
        val nearestShelter = tiles.indexOfFirst { this[it] == SHELTER }
        return Compartment(
            moves = Direction.entries.map { direction ->
                IntArray(tiles.size) { step(tiles[it], direction).let { to -> numbers[to.row][to.column] } }
            },
            isShelter = BooleanArray(tiles.size) { this[tiles[it]] == SHELTER },
            nearestShelter = if (nearestShelter < 0) -1 else distances[nearestShelter],
        )
    }
}

/**
 * The tiles one robot can reach, as numbers; it starts on 0. [moves] tells for every [Direction] and tile where the
 * instruction leads. [nearestShelter] is how far away it is, or -1.
 */
private class Compartment(val moves: List<IntArray>, val isShelter: BooleanArray, val nearestShelter: Int) {
    val size get() = isShelter.size

    /** Calls [action] with every tile from which a move in [direction] ends on [tile]. */
    inline fun forEachOrigin(tile: Int, direction: Int, action: (Int) -> Unit) {
        if (moves[direction][tile] == tile) action(tile)
        val behind = moves[direction xor 1][tile]
        if (behind != tile) action(behind)
    }
}

/** A compartment of a single tile, a shelter. Paired with it, a robot is as good as alone. */
private val NOBODY = Compartment(Direction.entries.map { IntArray(1) }, BooleanArray(1) { true }, nearestShelter = 0)

/** The fewest broadcasts known to lead to each joint position, [UNREACHABLE] for a new one. */
internal interface PositionTable {
    operator fun get(position: Long): Int

    operator fun set(position: Long, broadcasts: Int)
}

internal class HashedPositions : PositionTable {
    private val broadcasts = HashMap<Long, Int>()

    override fun get(position: Long): Int = broadcasts[position] ?: UNREACHABLE

    override fun set(position: Long, broadcasts: Int) {
        this.broadcasts[position] = broadcasts
    }
}

/** Counts down the joint positions that a search may still store. */
private class Budget(private var left: Int) {
    fun spend() {
        if (left == 0) unsupported("too many joint positions")
        left--
    }
}

/** The fewest broadcasts that bring two robots into shelters at once, from every pair of tiles. */
private class PairTable(robots: List<Compartment>, private val first: Int, private val second: Int) {
    private val width = robots[second].size
    private val broadcasts = IntArray(robots[first].size * width) { UNREACHABLE }

    init {
        // Breadth first, backwards from the shelters.
        val (one, other) = robots[first] to robots[second]
        val queue = IntArray(broadcasts.size)
        var end = 0
        for (pair in broadcasts.indices) {
            if (one.isShelter[pair / width] && other.isShelter[pair % width]) {
                broadcasts[pair] = 0
                queue[end++] = pair
            }
        }
        var next = 0
        while (next < end) {
            val pair = queue[next++]
            for (direction in Direction.entries.indices) {
                one.forEachOrigin(pair / width, direction) { row ->
                    other.forEachOrigin(pair % width, direction) { column ->
                        val origin = row * width + column
                        if (broadcasts[origin] == UNREACHABLE) {
                            broadcasts[origin] = broadcasts[pair] + 1
                            queue[end++] = origin
                        }
                    }
                }
            }
        }
    }

    /** For the robots of this pair when all robots stand on [tiles]. */
    operator fun get(tiles: IntArray): Int = broadcasts[tiles[first] * width + tiles[second]]
}

/**
 * A* over the joint positions of all robots, each packed into one Long. The estimate is what the most demanding
 * single robot or pair needs: never too much, and one broadcast lowers it by at most one. So the first
 * position taken from the queue with nothing left to do is optimal.
 */
private class BroadcastSearch(
    compartments: List<Compartment>,
    newTable: (Int) -> PositionTable,
    private val budget: Budget,
) {
    // Nobody comes first, so that it is paired with every robot.
    private val robots = listOf(NOBODY) + compartments
    private val shifts: IntArray
    private val masks = LongArray(robots.size) { (1L shl bitsFor(robots[it].size)) - 1 }
    private val tables: List<PairTable>
    private val fewest: PositionTable

    private class Entry(val position: Long, val made: Int)

    /** Stacks of positions by the broadcasts made and estimated. */
    private val queue = mutableListOf<MutableList<Entry>>()

    init {
        val ends = robots.runningFold(0) { bits, robot -> bits + bitsFor(robot.size) }
        if (ends.last() > Long.SIZE_BITS) unsupported("a joint position of more than 64 bits")
        shifts = ends.dropLast(1).toIntArray()
        fewest = newTable(ends.last())
        tables = robots.indices.flatMap { first ->
            (first + 1..robots.lastIndex)
                .filter { first == 0 || robots[first].size.toLong() * robots[it].size <= PAIR_LIMIT }
                .map { second -> PairTable(robots, first, second) }
        }
    }

    fun fewestInstructions(): Int {
        val tiles = IntArray(robots.size)
        val moved = IntArray(robots.size)
        reach(tiles, 0)
        var total = 0
        while (total < queue.size) {
            val entry = queue[total].removeLastOrNull()
            if (entry == null) {
                total++
                continue
            }
            if (fewest[entry.position] != entry.made) continue
            if (entry.made == total) return total
            unpack(entry.position, tiles)
            for (direction in Direction.entries.indices) {
                for (robot in tiles.indices) moved[robot] = robots[robot].moves[direction][tiles[robot]]
                reach(moved, entry.made + 1)
            }
        }
        noAnswer("the robots cannot all be in shelters at once")
    }

    /** Queues the position unless it was reached with as few broadcasts, or can never be completed. */
    private fun reach(tiles: IntArray, made: Int) {
        val position = pack(tiles)
        val known = fewest[position]
        if (known <= made) return
        val estimate = estimate(tiles)
        if (estimate == UNREACHABLE) return
        if (known == UNREACHABLE) budget.spend()
        fewest[position] = made
        while (queue.size <= made + estimate) queue += mutableListOf<Entry>()
        queue[made + estimate] += Entry(position, made)
    }

    private fun estimate(tiles: IntArray): Int {
        var estimate = 0
        for (table in tables) estimate = maxOf(estimate, table[tiles])
        return estimate
    }

    private fun pack(tiles: IntArray): Long {
        var position = 0L
        for (robot in tiles.indices) position = position or (tiles[robot].toLong() shl shifts[robot])
        return position
    }

    private fun unpack(position: Long, tiles: IntArray) {
        for (robot in tiles.indices) tiles[robot] = (position ushr shifts[robot] and masks[robot]).toInt()
    }
}

/** How many bits hold every number below [size]. */
private fun bitsFor(size: Int): Int = Int.SIZE_BITS - (size - 1).countLeadingZeroBits()

/** The regions, which blank lines separate. */
private fun parse(input: String): List<Region> {
    val regions = mutableListOf(mutableListOf<String>())
    for (line in input.split('\n').map { line -> line.trimEnd { it <= ' ' } }) {
        if (line.isEmpty()) {
            regions += mutableListOf<String>()
            continue
        }
        line.requireOnly("$CRYSTAL.$ROBOT$SHELTER")
        regions.last() += line
    }
    return regions.filter { it.isNotEmpty() }.ifEmpty { noAnswer("no region") }.map(::Region)
}
