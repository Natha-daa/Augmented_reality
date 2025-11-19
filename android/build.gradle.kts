allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")

    // Fix Kotlin JVM target compatibility without using afterEvaluate (avoids "already evaluated" error).
    // Configure any existing KotlinCompile tasks at configuration time.
    tasks.matching { it is org.jetbrains.kotlin.gradle.tasks.KotlinCompile }.configureEach {
        (this as org.jetbrains.kotlin.gradle.tasks.KotlinCompile).kotlinOptions {
            jvmTarget = "1.8"
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
