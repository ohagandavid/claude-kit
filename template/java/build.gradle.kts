// __PROJECT__: a small web app on Java 21, served by the JDK's own HTTP server, tested in
// Chromium with Playwright for Java through Cucumber-JVM stories on JUnit 5.
//   ./gradlew run                       the app on http://localhost:8080/
//   ./gradlew test                      every story and test (-DtestUser=<name> picks the user), then the
//                                       coverage: below 100% of lines or branches the run fails
//   ./gradlew test --tests '*HomePage*' one class; Cucumber's own filter: -Dcucumber.filter.name=<regex>
//   ./gradlew playwright --args="show-trace build/traces/<scenario>.zip"   (or codegen, install chromium)
plugins {
    application
    jacoco
}

group = "__package__"
version = "0.1.0"

java {
    toolchain { languageVersion = JavaLanguageVersion.of(21) }
}

repositories {
    mavenCentral()
}

// docker-test.sh reads this line to pick the matching mcr.microsoft.com/playwright/java image.
val playwrightVersion = "1.65.2"
val cucumberVersion = "7.34.9"
// JaCoCo measures which lines and branches of src/main/java the tests ran (the `coverage` task).
val jacocoVersion = "0.8.16"

jacoco {
    toolVersion = jacocoVersion
}

dependencies {
    testImplementation(platform("org.junit:junit-bom:5.14.5"))
    testImplementation(platform("io.cucumber:cucumber-bom:$cucumberVersion"))
    testImplementation("org.junit.jupiter:junit-jupiter")
    testImplementation("org.junit.platform:junit-platform-suite")
    testImplementation("io.cucumber:cucumber-java")
    testImplementation("io.cucumber:cucumber-junit-platform-engine")
    testImplementation("io.cucumber:cucumber-picocontainer")
    testImplementation("com.microsoft.playwright:playwright:$playwrightVersion")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")
}

application {
    mainClass = "__package__.App"
}

val testUser = providers.systemProperty("testUser").orElse("Ada Okafor")
val cucumberFilter = providers.systemProperty("cucumber.filter.name")

tasks.test {
    useJUnitPlatform()
    // The stories live outside the source sets; a changed story must rerun the tests.
    inputs.dir("tests/stories")
    inputs.property("testUser", testUser)
    systemProperty("testUser", testUser.get())
    cucumberFilter.orNull?.let { systemProperty("cucumber.filter.name", it) }
    // Quiet output: only what failed, in a line or two each.
    testLogging {
        events("failed")
        exceptionFormat = org.gradle.api.tasks.testing.logging.TestExceptionFormat.FULL
        showStackTraces = false
        showCauses = false
        showStandardStreams = false
    }
    // Only this run's failures leave a trace: an old trace would point at a test now passing.
    val traceDir = layout.buildDirectory.dir("traces")
    doFirst { traceDir.get().asFile.deleteRecursively() }
    finalizedBy("traces", "coverage")
}

// A run of only some tests (--tests, or Cucumber's filter) says little about the rest: its
// coverage is neither reported nor held.
val narrowed = cucumberFilter.isPresent ||
    gradle.startParameter.taskRequests.flatMap { it.args }.any { it == "--tests" || it.startsWith("--tests=") }

tasks.jacocoTestReport {
    // After the tests, and only when they passed: a failed run's coverage would mislead.
    dependsOn(tasks.test)
    onlyIf { !narrowed }
    reports {
        xml.required = true
        html.required = true
    }
}

// Every line and every branch of src/main/java must have run in the tests, the JUnit tests and
// the stories together. Below 100% the run fails, naming each file's lines that never ran and
// the branches never taken. The 100 is not a setting: it is lowered, or a class left out of
// the measure, only on the owner's say (CLAUDE.md, "Unit tests").
tasks.register("coverage") {
    description = "Fails unless the tests ran 100% of the lines and branches of src/main/java."
    group = "verification"
    dependsOn(tasks.jacocoTestReport)
    onlyIf { !narrowed }
    val xml = layout.buildDirectory.file("reports/jacoco/test/jacocoTestReport.xml")
    val html = "build/reports/jacoco/test/html/index.html"
    doLast {
        val factory = javax.xml.parsers.DocumentBuilderFactory.newInstance()
        // the report names a DTD that is not on this machine; it is not needed to read it
        factory.setFeature("http://apache.org/xml/features/nonvalidating/load-external-dtd", false)
        val report = factory.newDocumentBuilder().parse(xml.get().asFile).documentElement
        fun children(of: org.w3c.dom.Element, tag: String): List<org.w3c.dom.Element> {
            val out = mutableListOf<org.w3c.dom.Element>()
            val nodes = of.childNodes
            for (i in 0 until nodes.length) {
                val n = nodes.item(i)
                if (n is org.w3c.dom.Element && n.tagName == tag) out.add(n)
            }
            return out
        }
        // 100 only when everything ran: a share that would round up to it is shown as 99
        fun share(type: String): Int {
            val c = children(report, "counter").firstOrNull { it.getAttribute("type") == type } ?: return 100
            val missed = c.getAttribute("missed").toInt()
            val covered = c.getAttribute("covered").toInt()
            return if (missed == 0) 100 else minOf(99, 100 * covered / (missed + covered))
        }
        val lines = share("LINE")
        val branches = share("BRANCH")
        println("Coverage: $lines% of lines, $branches% of branches (line by line: $html)")
        if (lines == 100 && branches == 100) return@doLast
        for (pack in children(report, "package")) {
            for (file in children(pack, "sourcefile")) {
                val name = "src/main/java/${pack.getAttribute("name")}/${file.getAttribute("name")}"
                val rows = children(file, "line")
                val never = rows.filter { it.getAttribute("ci") == "0" && it.getAttribute("mi") != "0" }.map { it.getAttribute("nr") }
                if (never.isNotEmpty()) println("  $name: lines never run: ${never.joinToString(", ")}")
                for (row in rows.filter { it.getAttribute("ci") != "0" && it.getAttribute("mb") != "0" }) {
                    val missed = row.getAttribute("mb").toInt()
                    println("  $name: line ${row.getAttribute("nr")}: $missed of ${missed + row.getAttribute("cb").toInt()} branches never taken")
                }
            }
        }
        throw GradleException("Coverage is below 100%: add a test for what never ran, or delete code nothing needs. Line by line: $html")
    }
}

// Names the Playwright traces the failed tests left, so nobody has to go looking.
tasks.register("traces") {
    val dir = layout.buildDirectory.dir("traces")
    doLast {
        dir.get().asFile.listFiles { f -> f.name.endsWith(".zip") }?.sorted()?.forEach {
            println("trace: ${it.relativeTo(projectDir)}")
        }
    }
}

// Playwright's own command line: show-trace, codegen, install chromium, ...
tasks.register<JavaExec>("playwright") {
    description = "Runs Playwright's CLI: ./gradlew playwright --args=\"show-trace build/traces/<scenario>.zip\""
    classpath = sourceSets["test"].runtimeClasspath
    mainClass = "com.microsoft.playwright.CLI"
}
