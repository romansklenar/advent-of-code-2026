package aoc

import java.io.File
import kotlin.system.exitProcess
import kotlin.time.Duration
import kotlin.time.toKotlinDuration

internal actual fun readFile(path: String): String? = File(path).takeIf { it.isFile }?.readText()

internal actual fun environment(name: String): String? = System.getenv(name)

internal actual fun processorTime(): Duration =
    ProcessHandle.current().info().totalCpuDuration().orElse(java.time.Duration.ZERO).toKotlinDuration()

internal actual fun exit(status: Int): Nothing = exitProcess(status)
