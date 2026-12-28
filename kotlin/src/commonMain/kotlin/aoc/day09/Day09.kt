package aoc.day09

import aoc.Day
import aoc.Part
import aoc.malformed
import aoc.noAnswer
import aoc.plusExact
import aoc.requireOnly
import aoc.unsupported

val day09 = Day(
    9,
    Part(naive = ::partOneNaive, reference = ::partOne),
    Part(naive = ::partTwoNaive, reference = ::partTwo),
)

private const val UP = 0
private const val RIGHT = 1
private const val DOWN = 2
private const val LEFT = 3

private fun opposite(side: Int) = (side + 2) % 4

// A shape is the set of the sides it connects, one bit each.
private const val OBSTRUCTION = 0
private const val VERTICAL = (1 shl UP) or (1 shl DOWN)
private const val HORIZONTAL = (1 shl LEFT) or (1 shl RIGHT)
private const val CORNER_F = (1 shl DOWN) or (1 shl RIGHT)
private const val CORNER_7 = (1 shl DOWN) or (1 shl LEFT)
private const val CORNER_L = (1 shl UP) or (1 shl RIGHT)
private const val CORNER_J = (1 shl UP) or (1 shl LEFT)
private const val ALL_SIDES = 0b1111
private val SHAPES = listOf(VERTICAL, HORIZONTAL, CORNER_F, CORNER_7, CORNER_L, CORNER_J)

private fun Int.connects(side: Int): Boolean = this and (1 shl side) != 0

/** Sweeps over the whole board and crosses out shapes that fit no shape of a neighbour, until nothing changes. */
fun partOneNaive(input: String): Long {
    val board = Mainboard(input)
    val possible = Array(board.size) { listOf(OBSTRUCTION) }
    for (cell in board.traces) possible[cell] = board.possibleShapes(cell)
    do {
        var isStable = true
        for (cell in board.traces) {
            val fitting = possible[cell].filter { shape ->
                (UP..LEFT).all { side ->
                    possible[cell + board.steps[side]].any { it.connects(opposite(side)) == shape.connects(side) }
                }
            }
            if (fitting.isEmpty()) noAnswer("the traces contradict each other")
            if (fitting.size < possible[cell].size) isStable = false
            possible[cell] = fitting
        }
    } while (!isStable)
    return board.printTime { cell -> possible[cell].singleOrNull() }
}

fun partOne(input: String): Long {
    val board = Mainboard(input)
    val deduction = Deduction(board)
    if (!deduction.drawKnownShapes() || !deduction.deduce()) noAnswer("the traces contradict each other")
    return board.printTime(deduction::shape)
}

/** 6 × 6 tiles and their frame: the naive repair keeps every partly drawn board in memory. */
private const val NAIVE_LIMIT = 64

/** Draws the traces one by one in every way that fits, and only then looks which boards are a single circuit. */
fun partTwoNaive(input: String): Long {
    val board = Mainboard(input)
    if (board.size > NAIVE_LIMIT) unsupported("a board too large to try every drawing")
    val repaired = board.traces.fold(listOf(IntArray(board.size) { OBSTRUCTION })) { drawings, cell ->
        val shapes = board.possibleShapes(cell)
        drawings.flatMap { drawing ->
            shapes.filter { board.fits(it, cell, drawing) }.map { shape -> drawing.copyOf().also { it[cell] = shape } }
        }
    }
    val circuit = repaired.singleOrNull(board::isSingleCircuit) ?: noAnswer("not exactly one circuit")
    return board.printTime { circuit[it] }
}

/** Whether [shape] connects to the neighbours drawn already, above and to the left, and to no obstruction. */
private fun Mainboard.fits(shape: Int, cell: Int, drawing: IntArray): Boolean =
    shape.connects(UP) == drawing[cell + steps[UP]].connects(DOWN) &&
        shape.connects(LEFT) == drawing[cell + steps[LEFT]].connects(RIGHT) &&
        !(shape.connects(RIGHT) && cell + steps[RIGHT] !in traces) &&
        !(shape.connects(DOWN) && cell + steps[DOWN] !in traces)

/** Follows the circuit from the first trace until it returns there. */
private fun Mainboard.isSingleCircuit(drawing: IntArray): Boolean {
    val start = traces.firstOrNull() ?: return false
    var cell = start
    var cameFrom = -1
    var length = 0
    do {
        val side = (UP..LEFT).first { it != cameFrom && drawing[cell].connects(it) }
        cell += steps[side]
        cameFrom = opposite(side)
        length++
    } while (cell != start)
    return length == traces.size
}

/** So many guesses took about 0.3 s on two empty 7 × 7 rooms; a board that needs more is unsupported. */
private const val GUESS_LIMIT = 1 shl 20

fun partTwo(input: String, guessLimit: Int = GUESS_LIMIT): Long {
    val board = Mainboard(input)
    if (board.traces.isEmpty()) noAnswer("no traces")
    if (!board.isBalanced()) noAnswer("a circuit covers as many black tiles as white ones")
    return Circuit(board).printTimeOfOnlyRepair(guessLimit) ?: noAnswer("not exactly one circuit")
}

/** The sketch. Cells are numbered row by row, with a frame of obstructions so that every trace has four neighbours. */
private class Mainboard(input: String) {
    private val rows = input.trim('\r', '\n').split('\n').map { it.removeSuffix("\r") }
    private val stride = rows.first().length + 2
    val size = stride * (rows.size + 2)

    /** What to add to a cell for its neighbour on each side. */
    val steps = intArrayOf(-stride, 1, stride, -1)

    /** The cells of all traces, damaged or not. */
    val traces: IntArray

    init {
        if (rows.any { it.length != rows.first().length }) malformed("rows of different lengths")
        rows.forEach { it.requireOnly("#.|-F7LJ") }
        traces = IntArray(rows.sumOf { row -> row.count { it != '#' } })
        var count = 0
        for ((y, row) in rows.withIndex()) {
            for ((x, tile) in row.withIndex()) if (tile != '#') traces[count++] = (y + 1) * stride + x + 1
        }
    }

    private fun row(cell: Int) = cell / stride - 1

    private fun column(cell: Int) = cell % stride - 1

    /** The shape of an undamaged trace, null for a damaged one. */
    fun knownShape(cell: Int): Int? = when (rows[row(cell)][column(cell)]) {
        '|' -> VERTICAL
        '-' -> HORIZONTAL
        'F' -> CORNER_F
        '7' -> CORNER_7
        'L' -> CORNER_L
        'J' -> CORNER_J
        else -> null
    }

    fun possibleShapes(cell: Int): List<Int> = knownShape(cell)?.let(::listOf) ?: SHAPES

    /** On a chessboard every step of a circuit changes the colour, so it has as many tiles of one as of the other. */
    fun isBalanced(): Boolean = traces.count { (row(it) + column(it)) % 2 == 0 } * 2 == traces.size

    /** The sum over all traces, where [shapeOf] gives null for one not known. */
    inline fun printTime(shapeOf: (Int) -> Int?): Long = traces.fold(0L) { sum, cell ->
        val baseTime = when (shapeOf(cell)) {
            VERTICAL -> 2L
            HORIZONTAL -> 3L
            CORNER_F -> 5L
            CORNER_7 -> 7L
            CORNER_L -> 11L
            CORNER_J -> 13L
            else -> 0L
        }
        sum plusExact baseTime * (1 + row(cell) + 1000L * column(cell))
    }
}

/**
 * What is known about each side of each trace: it is joined to the neighbour, it is not, or it is still open. Every
 * trace has exactly two joined sides.
 */
private open class Deduction(protected val board: Mainboard) {
    private val joined = IntArray(board.size)
    private val open = IntArray(board.size)

    /** A stack of traces for [deduce] to look at: every trace once, and both traces of every side decided since. */
    private val changed = IntArray(board.traces.size * 5)
    private var changedCount = 0

    init {
        for (cell in board.traces) open[cell] = ALL_SIDES
        for (cell in board.traces) {
            for (side in UP..LEFT) if (open[cell + board.steps[side]] == 0) open[cell] = open[cell] xor (1 shl side)
        }
    }

    fun shape(cell: Int): Int? = joined[cell].takeIf { it.countOneBits() == 2 }

    protected fun isOpen(cell: Int, side: Int): Boolean = open[cell].connects(side)

    protected fun hasJoinedSide(cell: Int): Boolean = joined[cell] != 0

    protected fun firstOpenSide(cell: Int): Int? = (UP..LEFT).firstOrNull { isOpen(cell, it) }

    /** Like every function that decides something, returns false on a contradiction. */
    fun drawKnownShapes(): Boolean {
        for (cell in board.traces) {
            val shape = board.knownShape(cell) ?: continue
            for (side in UP..LEFT) if (!decide(cell, side, shape.connects(side))) return false
        }
        // Every trace once, not again for each side drawn.
        changedCount = 0
        for (cell in board.traces) changed[changedCount++] = cell
        return true
    }

    /** Decides every side that follows from the other sides of its trace. */
    fun deduce(): Boolean {
        while (changedCount > 0) {
            val cell = changed[--changedCount]
            val missing = 2 - joined[cell].countOneBits()
            val candidates = open[cell].countOneBits()
            if (missing > candidates) return false
            if (missing != 0 && missing != candidates) continue
            for (side in UP..LEFT) if (isOpen(cell, side) && !decide(cell, side, join = missing != 0)) return false
        }
        return true
    }

    protected fun decide(cell: Int, side: Int, join: Boolean): Boolean {
        if (!isOpen(cell, side)) return joined[cell].connects(side) == join
        val neighbour = cell + board.steps[side]
        if (join && (shape(cell) != null || shape(neighbour) != null)) return false
        toggle(cell, side, join)
        changed[changedCount++] = cell
        changed[changedCount++] = neighbour
        return onDecision(cell, side, join)
    }

    protected open fun onDecision(cell: Int, side: Int, join: Boolean): Boolean = true

    /** Makes the decision or takes it back, on both sides of the border between the two traces. */
    private fun toggle(cell: Int, side: Int, join: Boolean) {
        val neighbour = cell + board.steps[side]
        open[cell] = open[cell] xor (1 shl side)
        open[neighbour] = open[neighbour] xor (1 shl opposite(side))
        if (join) {
            joined[cell] = joined[cell] xor (1 shl side)
            joined[neighbour] = joined[neighbour] xor (1 shl opposite(side))
        }
    }

    /** Opens a side again; true when it was joined. */
    protected fun takeBack(cell: Int, side: Int): Boolean {
        changedCount = 0
        return joined[cell].connects(side).also { wasJoined -> toggle(cell, side, wasJoined) }
    }
}

/** Traces that form one closed circuit. */
private class Circuit(board: Mainboard) : Deduction(board) {
    /** For each end of a path of joined traces the other end. Between them are old values, which [undo] relies on. */
    private val otherEnd = IntArray(board.size) { it }
    private var joints = 0

    /** Every decision so far, as cell * 4 + side: guesses are taken back, not tried on a copy of the board. */
    private val decisions = IntArray(board.traces.size * 2)
    private var decisionCount = 0

    /** The traces that need a guess or follow from one, in the order of the board. */
    private var candidates = emptyList<Int>()

    /** A side joined to see what follows, of one of the [candidates]; [decisionsBefore] were made earlier. */
    private class Guess(val candidate: Int, val side: Int, val decisionsBefore: Int)

    private val guesses = ArrayDeque<Guess>()

    /** The print time of the repaired board, or null unless there is exactly one way to repair it. */
    fun printTimeOfOnlyRepair(guessLimit: Int): Long? {
        var printTime: Long? = null
        var guessCount = 0
        var isPossible = drawKnownShapes() && deduce()
        candidates = board.traces.filter { firstOpenSide(it) != null }
        while (true) {
            val undecided = if (isPossible) firstUndecided() else null
            if (undecided != null) {
                if (guessCount++ == guessLimit) unsupported("more than $guessLimit guesses")
                isPossible = guess(undecided)
                continue
            }
            if (isPossible) {
                if (printTime != null) return null
                printTime = board.printTime(::shape)
            }
            if (guesses.isEmpty()) return printTime
            isPossible = ruleOutLastGuess()
        }
    }

    /** All candidates before the last guess are decided, so the search can start there. */
    private fun firstUndecided(): Int? =
        ((guesses.lastOrNull()?.candidate ?: 0)..<candidates.size).firstOrNull { firstOpenSide(candidates[it]) != null }

    private fun guess(candidate: Int): Boolean {
        val side = firstOpenSide(candidates[candidate]) ?: return true
        guesses += Guess(candidate, side, decisionCount)
        return decide(candidates[candidate], side, join = true) && deduce()
    }

    private fun ruleOutLastGuess(): Boolean {
        val guess = guesses.removeLast()
        while (decisionCount > guess.decisionsBefore) undo(decisions[--decisionCount])
        return decide(candidates[guess.candidate], guess.side, join = false) && deduce()
    }

    override fun onDecision(cell: Int, side: Int, join: Boolean): Boolean {
        decisions[decisionCount++] = cell * 4 + side
        if (!join) return true
        joints++
        val neighbour = cell + board.steps[side]
        // The last side of the circuit: keepOpen rules out every other one between two ends.
        if (otherEnd[cell] == neighbour) return true
        val start = otherEnd[cell]
        val end = otherEnd[neighbour]
        otherEnd[start] = end
        otherEnd[end] = start
        return keepOpen(start, end)
    }

    /** The two ends of a path must not meet before it holds every trace. */
    private fun keepOpen(start: Int, end: Int): Boolean {
        val side = board.steps.indexOf(end - start)
        if (side < 0 || !isOpen(start, side) || joints + 1 == board.traces.size) return true
        return decide(start, side, join = false)
    }

    private fun undo(decision: Int) {
        val cell = decision / 4
        val side = decision % 4
        if (!takeBack(cell, side)) return
        joints--
        // A trace joined only by this decision was an end itself. Otherwise its old value is still the other end.
        val neighbour = cell + board.steps[side]
        val start = if (hasJoinedSide(cell)) otherEnd[cell] else cell
        val end = if (hasJoinedSide(neighbour)) otherEnd[neighbour] else neighbour
        otherEnd[start] = cell
        otherEnd[end] = neighbour
    }
}
