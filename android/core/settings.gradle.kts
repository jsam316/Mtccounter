// Used only for working on the logic by itself, which needs no Android SDK:
//   cd android && ./gradlew -p core test
pluginManagement {
    repositories {
        gradlePluginPortal()
        mavenCentral()
    }
    plugins { id("org.jetbrains.kotlin.jvm") version "2.2.20" }
}
dependencyResolutionManagement { repositories { mavenCentral() } }

rootProject.name = "core"
