plugins { kotlin("multiplatform") version "2.5.0" }

kotlin {
    jvm()
    // Never built. With a second target the compiler checks the common code against the common standard
    // library (compileCommonMainKotlinMetadata), so a solution cannot use java.* and stays portable.
    @OptIn(org.jetbrains.kotlin.gradle.ExperimentalWasmDsl::class)
    wasmWasi { wasmtime() }
    // Kotlin/Native, only with -Pnative: its compiler and libraries are a large download.
    if (providers.gradleProperty("native").isPresent) {
        linuxX64 { binaries.executable(listOf(RELEASE)) { entryPoint = "aoc.main" } }
    }
    compilerOptions { allWarningsAsErrors = true }
    sourceSets { commonTest.dependencies { implementation(kotlin("test")) } }
}

tasks.withType<Test>().configureEach {
    useJUnitPlatform()
    maxHeapSize = "2g"
    maxParallelForks = 3
    // The data are outside the project: always run, never reuse an old result.
    outputs.upToDateWhen { false }
    // Name the failing tests although the Makefile asks Gradle to be quiet.
    testLogging {
        quiet {
            events("failed")
            exceptionFormat = org.gradle.api.tasks.testing.logging.TestExceptionFormat.FULL
            showStackTraces = false
        }
    }
}

// build/dist: our classes and the standard library, to run with plain `java` (see the Makefile).
tasks.register<Sync>("dist") {
    dependsOn("compileCommonMainKotlinMetadata")
    from(tasks.named("jvmJar"), configurations.named("jvmRuntimeClasspath"))
    into(layout.buildDirectory.dir("dist"))
}
