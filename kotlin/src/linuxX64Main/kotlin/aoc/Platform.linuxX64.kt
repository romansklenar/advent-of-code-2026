@file:OptIn(ExperimentalForeignApi::class)

package aoc

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.addressOf
import kotlinx.cinterop.toKString
import kotlinx.cinterop.usePinned
import platform.posix.CLOCKS_PER_SEC
import platform.posix.clock
import platform.posix.fclose
import platform.posix.fopen
import platform.posix.fread
import platform.posix.getenv
import kotlin.system.exitProcess
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

internal actual fun readFile(path: String): String? {
    val file = fopen(path, "rb") ?: return null
    val buffer = ByteArray(1 shl 16)
    var content = ByteArray(0)
    while (true) {
        val count = buffer.usePinned { fread(it.addressOf(0), 1u, buffer.size.toULong(), file) }.toInt()
        if (count == 0) break
        content += buffer.copyOf(count)
    }
    fclose(file)
    return content.decodeToString()
}

internal actual fun environment(name: String): String? = getenv(name)?.toKString()

internal actual fun processorTime(): Duration = (clock().toDouble() / CLOCKS_PER_SEC.toDouble()).seconds

internal actual fun exit(status: Int): Nothing = exitProcess(status)
