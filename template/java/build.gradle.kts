// __PROJECT__: a small web app on Java 21, served by the JDK's own HTTP server, tested in
// Chromium with Playwright for Java through Cucumber-JVM stories on JUnit 5.
//   ./gradlew run                       the app on http://localhost:8080/
//   ./gradlew test                      every story and test (-DtestUser=<name> picks the user)
//   ./gradlew test --tests '*HomePage*' one class; Cucumber's own filter: -Dcucumber.filter.name=<regex>
//   ./gradlew playwright --args="show-trace build/traces/<scenario>.zip"   (or codegen, install chromium)
plugins {
    application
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
    finalizedBy("traces")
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
