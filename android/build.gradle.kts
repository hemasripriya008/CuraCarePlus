// // Root build.gradle.kts

allprojects {
//     repositories {
//         google()
//         mavenCentral()
//     }
// }

// // Optional: redirect build directory (safe to keep or remove)
// val newBuildDir = rootProject.layout.buildDirectory.dir("../../build").get()
// rootProject.layout.buildDirectory.value(newBuildDir)

// subprojects {
//     val subBuildDir = newBuildDir.dir(project.name)
//     project.layout.buildDirectory.value(subBuildDir)
// }

// // ✅ Clean task
// tasks.register<Delete>("clean") {
//     delete(rootProject.layout.buildDirectory)
// }
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Optional: redirect build directory (safe to keep or remove)
val newBuildDir = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val subBuildDir = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(subBuildDir)
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
