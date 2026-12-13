plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

import java.io.File
import java.util.Properties

android {
    namespace = "com.okoasem.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.okoasem.mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Load production signing configuration from key.properties (excluded from source control)
    // key.properties must define: storeFile, storePassword, keyAlias, keyPassword
    val keyPropsFile = rootProject.file("key.properties")
    if (keyPropsFile.exists()) {
        val keyProps = Properties()
        keyPropsFile.inputStream().use { keyProps.load(it) }

        val storeFile = keyProps.getProperty("storeFile") ?: ""
        val storePassword = keyProps.getProperty("storePassword") ?: ""
        val keyAlias = keyProps.getProperty("keyAlias") ?: ""
        val keyPassword = keyProps.getProperty("keyPassword") ?: ""

        if (storeFile.isNotEmpty() && storePassword.isNotEmpty() && keyAlias.isNotEmpty() && keyPassword.isNotEmpty()) {
            signingConfigs {
                create("release") {
                    this.storeFile = File(storeFile)
                    this.storePassword = storePassword
                    this.keyAlias = keyAlias
                    this.keyPassword = keyPassword
                }
            }
        }
    }

    buildTypes {
        release {
            // Use production signing config if key.properties exists (loaded above).
            // Fails with clear error if production signing is not configured.
            val hasReleaseSigningConfig = signingConfigs.findByName("release") != null
            if (hasReleaseSigningConfig) {
                signingConfig = signingConfigs.getByName("release")
            } else if (gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }) {
                error("""
                    Production release signing is not configured.
                    Create 'android/key.properties' with storeFile, storePassword, keyAlias, keyPassword.
                    See 'android/key.properties.example' for template.
                """.trimIndent())
            }
        }
    }

    lint {
        abortOnError = false
        checkReleaseBuilds = false
        disable.addAll(listOf("PropertyEscape", "MissingPermission"))
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    testImplementation("junit:junit:4.13.2")
}