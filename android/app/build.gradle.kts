import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

// Push (FCM): solo se activa si el dueño puso app/google-services.json (no está en git).
// Sin ese archivo el build compila igual y el push queda apagado (BuildConfig.PUSH_ENABLED = false).
val hasGoogleServices = file("google-services.json").exists()
if (hasGoogleServices) apply(plugin = "com.google.gms.google-services")

// Firma de release: rutas y contraseñas en android/keystore.properties (fuera de git; ver README).
// Sin ese archivo el build funciona igual, pero el AAB/APK de release sale sin firmar.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("keystore.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKeystore = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !keystoreProperties.getProperty(it).isNullOrBlank() }

android {
    namespace = "com.spotmybrew.app"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.spotmybrew.app"
        minSdk = 26
        targetSdk = 36
        versionCode = 13
        versionName = "1.7.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        buildConfigField("boolean", "PUSH_ENABLED", hasGoogleServices.toString())
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            // 10.0.2.2 = localhost de tu computadora desde el emulador.
            // Otro puerto local: ./gradlew installDebug -PapiUrl=http://10.0.2.2:3100/
            val apiUrl = (project.findProperty("apiUrl") as String?) ?: "http://10.0.2.2:3000/"
            buildConfigField("String", "API_BASE_URL", "\"$apiUrl\"")
        }
        release {
            isMinifyEnabled = true
            signingConfig = signingConfigs.findByName("release")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            buildConfigField("String", "API_BASE_URL", "\"https://api.spotmybrew.com/\"")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    // Idiomas: genera locales_config.xml (idioma por app en Android 13+) a partir de las carpetas values-xx;
    // el idioma de res/values está en res/resources.properties (es).
    androidResources { generateLocaleConfig = true }
    // El idioma se cambia dentro de la app: el AAB debe traer todos los idiomas (sin split por idioma).
    bundle { language { enableSplit = false } }
    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.material3)
    implementation(libs.compose.icons)
    implementation(libs.compose.tooling.preview)
    debugImplementation(libs.compose.tooling)
    implementation(libs.activity.compose)
    implementation(libs.lifecycle.viewmodel.compose)
    implementation(libs.lifecycle.runtime.compose)
    implementation(libs.navigation.compose)
    implementation(libs.retrofit)
    implementation(libs.retrofit.serialization)
    implementation(libs.okhttp)
    implementation(libs.serialization.json)
    implementation(libs.coil.compose)
    implementation(libs.play.location)
    implementation(libs.coroutines.play)
    implementation(libs.maplibre)
    implementation(libs.biometric)
    implementation(libs.appcompat)
    implementation(platform(libs.firebase.bom))
    implementation(libs.firebase.messaging)
    // Contrato v7 §3: video corto (Media3: reproducir y comprimir a 720p) y cámara de stories (CameraX).
    implementation(libs.media3.exoplayer)
    implementation(libs.media3.ui)
    implementation(libs.media3.transformer)
    implementation(libs.media3.effect)
    implementation(libs.camerax.core)
    implementation(libs.camerax.camera2)
    implementation(libs.camerax.lifecycle)
    implementation(libs.camerax.video)
    implementation(libs.camerax.view)
    // Contrato v12: "Traducir" en el teléfono (detectar idioma y traducir).
    implementation(libs.mlkit.language.id)
    implementation(libs.mlkit.translate)
    testImplementation(libs.junit)
}
