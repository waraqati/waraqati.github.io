import java.util.Properties

// تطبيق أندرويد المربوط بالموقع: يفتح ورقتي بشاشة كاملة، وكل تحديث للموقع
// يصل إليه وحده. لا يُبنى من جديد إلا لتغيير الأيقونة أو الرابط.
plugins {
    id("com.android.application")
}

val keyFile = rootProject.file("key.properties")
val keyProps = Properties().apply {
    if (keyFile.exists()) keyFile.inputStream().use { load(it) }
}

android {
    namespace = "com.waraqati.exams"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.waraqati.exams"
        minSdk = 24
        targetSdk = 36
        versionCode = 101
        versionName = "3.0.1"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.getByName(if (keyFile.exists()) "release" else "debug")
        }
    }
}

dependencies {
    implementation("com.google.androidbrowserhelper:androidbrowserhelper:2.8.0")
}
