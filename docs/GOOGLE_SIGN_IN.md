# Google Sign-In setup (EazyLearning)

Your Android project uses **Kotlin DSL** (`*.gradle.kts`) — **not Groovy** (`*.gradle`).

## 1. Place `google-services.json`

Put the file here (exact path):

```
android/app/google-services.json
```

Package name in Firebase must be: **`com.eazylearning.app`**

> If Gradle fails with “File google-services.json is missing”, the file is in the wrong folder or wrong name.

---

## 2. Android Gradle (already configured — Kotlin DSL)

**`android/settings.gradle.kts`**
```kotlin
id("org.jetbrains.kotlin.android") version "2.2.21" apply false
id("com.google.gms.google-services") version "4.4.4" apply false
```

**`android/app/build.gradle.kts`** — Java 17 required for Firebase + AGP 8.9:
```kotlin
compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}
kotlinOptions {
    jvmTarget = JavaVersion.VERSION_17.toString()
}
```

No Groovy `classpath` or `apply plugin` lines are needed.

---

## 3. Get SHA-1 fingerprints (PowerShell)

From the **`android`** folder, use `.\` before `gradlew`:

```powershell
cd D:\eazylearning\android
.\gradlew signingReport
```

Or from upload keystore directly:

```powershell
keytool -list -v -keystore D:\eazylearning\android\app\upload-keystore.jks -alias upload
```

Add **both** SHA-1 values in Firebase → Project settings → Your Android app:
- **Debug** (for `flutter run`)
- **Release** (upload keystore — for Play Store builds)

---

## 4. Web client ID (for backend id_token)

Open `android/app/google-services.json` and find the OAuth client with **`client_type`: 3** (Web). Copy its `client_id`:

```json
"oauth_client": [
  {
    "client_type": 3,
    "client_id": "123456789-xxxx.apps.googleusercontent.com"
  }
]
```

Use that as `GOOGLE_SERVER_CLIENT_ID` below.

---

## 5. Backend (required)

Your Django/backend team must implement:

```
POST /api/auth/google/
Body: { "id_token": "<google_id_token>" }
Response: { "access": "...", "refresh": "..." }
```

Then `GET /api/auth/profile/` returns the student profile.

---

## 6. Run the app with Google Sign-In enabled

```powershell
cd D:\eazylearning
flutter run `
  --dart-define=ENABLE_GOOGLE_SIGN_IN=true `
  --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```

Release build:

```powershell
flutter build appbundle --release `
  --dart-define=ENABLE_GOOGLE_SIGN_IN=true `
  --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```

---

## 7. Verify

1. Login screen shows **Continue with Google**
2. Pick a Google account
3. If backend is ready → JWT login + home screen
4. If backend is not ready → API error (expected until `/api/auth/google/` exists)

---

## Checklist

| Step | Done? |
|------|--------|
| `google-services.json` in `android/app/` | |
| Firebase Android app package `com.eazylearning.app` | |
| Debug + release SHA-1 added in Firebase | |
| Web client ID copied to `GOOGLE_SERVER_CLIENT_ID` | |
| Backend `POST /api/auth/google/` | |
| Run with `ENABLE_GOOGLE_SIGN_IN=true` | |
