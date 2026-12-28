package aoc.day10

/** The arrays for a whole input have at most this many entries, else many small regions could fill any number of them. */
private const val ARRAY_LIMIT = 4L * POSITION_LIMIT

/** The reference with a flat array in place of the hash map, for every region whose array is small enough. */
fun partTwoBest(input: String, limit: Int = POSITION_LIMIT): Long {
    var entriesLeft = ARRAY_LIMIT
    return searchBroadcasts(input, limit) { bits ->
        // Shifting by 64 is shifting by 0, so the bits need a check of their own.
        val entries = if (bits < Int.SIZE_BITS) 1L shl bits else Long.MAX_VALUE
        if (entries <= minOf(entriesLeft, POSITION_LIMIT.toLong())) {
            entriesLeft -= entries
            IndexedPositions(entries.toInt())
        } else {
            HashedPositions()
        }
    }
}

/** One entry for every joint position. */
private class IndexedPositions(size: Int) : PositionTable {
    private val broadcasts = IntArray(size) { UNREACHABLE }

    override fun get(position: Long): Int = broadcasts[position.toInt()]

    override fun set(position: Long, broadcasts: Int) {
        this.broadcasts[position.toInt()] = broadcasts
    }
}
