// __PROJECT__ (Gradle's root project takes the slug).
plugins {
    // Lets Gradle download a Java 21 for the toolchain on a machine that has none.
    id("org.gradle.toolchains.foojay-resolver-convention") version "1.0.0"
}
rootProject.name = "__project__"
