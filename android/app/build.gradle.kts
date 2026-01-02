// // plugins {
// //     id("com.android.application")
// //     id("kotlin-android")
// //     id("dev.flutter.flutter-gradle-plugin")
// //     id("com.google.gms.google-services") // ✅ for Firebase
// // }

// // android {
// //     namespace = "com.example.wound_tracker"
// //     compileSdk = 34

// //     defaultConfig {
// //         applicationId = "com.example.wound_tracker"
// //         minSdk = flutter.minSdkVersion
// //         targetSdk = 34
// //         versionCode = 1
// //         versionName = "1.0"
// //     }

// //     buildTypes {
// //         getByName("release") {
// //             isMinifyEnabled = false
// //             proguardFiles(
// //                 getDefaultProguardFile("proguard-android-optimize.txt"),
// //                 "proguard-rules.pro"
// //             )
// //         }
// //     }
// // }

// // flutter {
// //     source = "../.."
// // }

// // dependencies {
// //     implementation("androidx.core:core-ktx:1.13.1")
// //     implementation("androidx.appcompat:appcompat:1.7.0")
// //     implementation("com.google.android.material:material:1.12.0")
// //     implementation("com.google.firebase:firebase-analytics")
// // }
// plugins {
//     id("com.android.application")
//     id("kotlin-android")
//     id("dev.flutter.flutter-gradle-plugin")
//     id("com.google.gms.google-services") // ✅ for Firebase
// }

// android {
//     namespace = "com.example.wound_tracker"
//     compileSdk = 34

//     defaultConfig {
//         applicationId = "com.example.wound_tracker"
//         minSdk = flutter.minSdkVersion
//         targetSdk = 34
//         versionCode = 1
//         versionName = "1.0"
//     }

//     buildTypes {
//         getByName("release") {
//             isMinifyEnabled = false
//             isShrinkResources = false  // 👈 disable shrinking to remove the error
//             proguardFiles(
//                 getDefaultProguardFile("proguard-android-optimize.txt"),
//                 "proguard-rules.pro"
//             )
//         }
//         getByName("debug") {
//             isMinifyEnabled = false
//             isShrinkResources = false  // 👈 also disable here to be safe
//         }
//     }
// }

// flutter {
//     source = "../.."
// }

// dependencies {
//     implementation("androidx.core:core-ktx:1.13.1")
//     implementation("androidx.appcompat:appcompat:1.7.0")
//     implementation("com.google.android.material:material:1.12.0")
//     implementation("com.google.firebase:firebase-analytics")
// }

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Defines a function to get the local properties
fun getLocalProperty(key: String): String {
    val properties = java.util.Properties()
    val localPropertiesFile = project.rootProject.file("local.properties")
    if (localPropertiesFile.exists()) {
        properties.load(java.io.FileInputStream(localPropertiesFile))
    }
    return properties.getProperty(key) ?: ""
}

android {
    namespace = "com.example.wound_tracker"
    compileSdk = getLocalProperty("flutter.compileSdkVersion").toInt()

    defaultConfig {
        applicationId = "com.example.wound_tracker"
        minSdk = getLocalProperty("flutter.minSdkVersion").toInt()
        targetSdk = getLocalProperty("flutter.targetSdkVersion").toInt()
        versionCode = 1
        versionName = "1.0"
    }

    buildTypes {
        getByName("release") {
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            // Add any release-specific configurations here
        }
    }
} // <-- THIS WAS THE MISSING BRACE

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("com.google.android.material:material:1.12.0")
    implementation("com.google.firebase:firebase-analytics")
}