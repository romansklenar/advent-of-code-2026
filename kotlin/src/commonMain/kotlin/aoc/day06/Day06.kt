package aoc.day06

import aoc.Day
import aoc.Part
import aoc.malformed
import aoc.noAnswer
import aoc.toNumber
import aoc.words

val day06 = Day(
    6,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

fun partOneNaive(input: String): Long = untangleNaive(input).middle()

fun partTwoNaive(input: String): String = untangleNaive(input).locate(ANCHORS, WANTED)

fun partOne(input: String): Long = untangle(input).middle()

fun partTwo(input: String): String = untangle(input).locate(ANCHORS, WANTED)

/** A column and a row of the grid, or coordinates; both far too small to overflow. */
internal data class Point(val x: Int, val y: Int) {
    operator fun minus(other: Point) = Point(x - other.x, y - other.y)

    operator fun plus(other: Point) = Point(x + other.x, y + other.y)
}

/** Where the puzzle puts three of the lights, and the light it asks for. */
private val ANCHORS = mapOf(1L to Point(47, 30), 2L to Point(29, 59), 3L to Point(56, 35))
private const val WANTED = 2026L

/** The four turns, then the same four after a flip. */
private val orientations = listOf<(Point) -> Point>(
    { (x, y) -> Point(x, y) },
    { (x, y) -> Point(-y, x) },
    { (x, y) -> Point(-x, -y) },
    { (x, y) -> Point(y, -x) },
    { (x, y) -> Point(-x, y) },
    { (x, y) -> Point(-y, -x) },
    { (x, y) -> Point(x, -y) },
    { (x, y) -> Point(y, x) },
)

/** The IDs of the untangled lights, row by row, in one of the eight orientations. */
internal class Grid(private val rows: List<List<Long>>) {
    fun middle(): Long {
        if (rows.size % 2 == 0) noAnswer("a grid with an even side has no middle")
        return rows[rows.size / 2][rows.size / 2]
    }

    /** The coordinates of the [wanted] light once the grid is turned, flipped and shifted onto the [anchors]. */
    fun locate(anchors: Map<Long, Point>, wanted: Long): String {
        val targets = anchors.mapKeys { (id, _) -> placeOf(id) }
        val place = placeOf(wanted)
        val points = orientations.mapNotNull { orient ->
            val shifts = targets.map { (anchor, target) -> target - orient(anchor) }
            shifts.distinct().singleOrNull()?.let { shift -> orient(place) + shift }
        }
        // Anchors on one line fit two orientations or none. Two agree only on the lights of that line.
        val (x, y) = points.distinct().singleOrNull() ?: noAnswer("the anchors do not give light $wanted one place")
        return "$x,$y"
    }

    private fun placeOf(id: Long): Point {
        for ((y, row) in rows.withIndex()) {
            val x = row.indexOf(id)
            if (x >= 0) return Point(x, y)
        }
        noAnswer("there is no light $id")
    }
}

private class Light(val id: Long) {
    val neighbours = ArrayList<Light>(4)
    var isPlaced = false

    fun connect(other: Light) {
        if (other in neighbours) return
        if (neighbours.size == 4) notAGrid()
        neighbours += other
    }
}

/** Lays the lights out row by row: below each light comes its only neighbour that has no place yet. */
internal fun untangle(input: String): Grid {
    val lights = readLights(input)
    val top = topRow(lights)
    val side = top.size
    if (lights.size.toLong() != side.toLong() * side) notAGrid()
    val rows = generateSequence(top) { above -> above.map { it.placeNeighbour() } }.take(side).toList()

    // Nothing above asked whether a choice was forced. But every light now has a place and is wired to the one above
    // it, so if the lights of each row are wired too, the grid is complete, and the count leaves no other wire.
    val rowsAreWired = rows.all { row -> row.zipWithNext().all { (left, right) -> right in left.neighbours } }
    val wireEnds = lights.sumOf { it.neighbours.size.toLong() }
    if (!rowsAreWired || wireEnds != 4L * side * (side - 1)) notAGrid()
    return Grid(rows.map { row -> row.map { it.id } })
}

/** The lights in the order in which the input mentions them. */
private fun readLights(input: String): List<Light> {
    val lights = mutableListOf<Light>()
    val byId = HashMap<Long, Light>()
    fun light(id: Long) = byId.getOrPut(id) { Light(id).also { lights += it } }
    for ((one, other) in readWires(input)) {
        light(one).connect(light(other))
        light(other).connect(light(one))
    }
    return lights
}

/** From a corner, which has two wires, along the edge, where lights have three, to the next corner. */
private fun topRow(lights: List<Light>): List<Light> {
    val corner = lights.find { it.neighbours.size == 2 } ?: notAGrid()
    corner.isPlaced = true
    val row = mutableListOf(corner)
    do {
        row += row.last().placeNeighbour(mostWires = 3)
    } while (row.last().neighbours.size == 3)
    return row
}

private fun Light.placeNeighbour(mostWires: Int = 4): Light {
    val next = neighbours.find { !it.isPlaced && it.neighbours.size <= mostWires } ?: notAGrid()
    next.isPlaced = true
    return next
}

/**
 * Works out every light's column and row from its distances to two corners on the same side, then compares the wires
 * with those of a grid.
 */
internal fun untangleNaive(input: String): Grid {
    // Linked sets and maps, so that the first corner does not depend on a hash.
    val wires = readWires(input).map { (one, other) -> setOf(one, other) }.toSet()
    val neighbours = wires.flatten().distinct().associateWith { mutableSetOf<Long>() }
    for ((one, other) in wires.map { it.toList() }) {
        neighbours.getValue(one) += other
        neighbours.getValue(other) += one
    }

    val corners = neighbours.keys.filter { neighbours.getValue(it).size == 2 }
    if (corners.size != 4) notAGrid()
    val fromLeft = distances(corners.first(), neighbours)
    if (fromLeft.size != neighbours.size) notAGrid()
    val right = corners.drop(1).minBy { fromLeft.getValue(it) }
    val fromRight = distances(right, neighbours)
    val width = fromLeft.getValue(right)
    val side = width + 1
    if (neighbours.size.toLong() != side.toLong() * side) notAGrid()

    // On a grid, fromLeft = x + y and fromRight = (width - x) + y.
    val lights = neighbours.keys.associateBy { id ->
        val difference = fromLeft.getValue(id) - fromRight.getValue(id)
        val sum = fromLeft.getValue(id) + fromRight.getValue(id)
        Point((difference + width) / 2, (sum - width) / 2)
    }
    val rows = List(side) { y -> List(side) { x -> lights[Point(x, y)] ?: notAGrid() } }
    val columns = List(side) { x -> rows.map { it[x] } }
    val gridWires = (rows + columns).flatMap { line -> line.zipWithNext { one, other -> setOf(one, other) } }
    if (gridWires.toSet() != wires) notAGrid()
    return Grid(rows)
}

/** The number of wires from [start] to every light that it is connected with. */
private fun distances(start: Long, neighbours: Map<Long, Set<Long>>): Map<Long, Int> {
    val distances = mutableMapOf(start to 0)
    val queue = ArrayDeque(listOf(start))
    while (queue.isNotEmpty()) {
        val light = queue.removeFirst()
        for (next in neighbours.getValue(light)) {
            if (next in distances) continue
            distances[next] = distances.getValue(light) + 1
            queue += next
        }
    }
    return distances
}

/** The wires as pairs of IDs, one for each time the input lists them. Every word is a line `ID-ID,ID,…`. */
private fun readWires(input: String): List<Pair<Long, Long>> {
    val wires = input.words.flatMap { line ->
        val sides = line.split('-')
        if (sides.size != 2) malformed("not one light and its neighbours: ${line.take(30)}")
        val light = sides[0].toNumber()
        sides[1].split(',').map { light to it.toNumber() }
    }
    if (wires.isEmpty()) noAnswer("there are no lights")
    if (wires.any { (one, other) -> one == other }) malformed("a light is wired to itself")
    return wires
}

private fun notAGrid(): Nothing = malformed("the wires do not form a square grid")
