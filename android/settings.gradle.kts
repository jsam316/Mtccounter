pluginManagement {
    repositories {
        gradlePluginPortal()
        google()
        mavenCentral()
    }
}
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "MtcCounter"
include(":core")
// -PcoreOnly builds and tests the logic without the Android SDK.
if (!providers.gradleProperty("coreOnly").isPresent) include(":app")
