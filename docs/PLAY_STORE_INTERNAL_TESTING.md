# Google Play — Internal testing upload

Use this checklist to publish **EazyLearning** (`com.eazylearning.app`) for internal testing.

## 1. Create upload keystore (one-time)

From the project root, run in PowerShell:

```powershell
keytool -genkey -v `
  -keystore android/app/upload-keystore.jks `
  -storetype JKS `
  -keyalg RSA `
  -keysize 2048 `
  -validity 10000 `
  -alias upload `
  -dname "CN=EazyLearning, OU=Mobile, O=EazyLearning, C=IN"
```

You will be asked for a **store password** and **key password**. Save both somewhere safe — you need them for every release.

**Back up** `android/app/upload-keystore.jks` securely. If you lose it, you cannot update the same Play listing without Google support.

## 2. Configure signing

Copy the example file and edit it:

```powershell
copy android\key.properties.example android\key.properties
```

Edit `android/key.properties`:

```properties
storePassword=<your store password>
keyPassword=<your key password>
keyAlias=upload
storeFile=app/upload-keystore.jks
```

Both `key.properties` and `*.jks` are gitignored — they stay on your machine only.

## 3. Build release App Bundle (AAB)

Google Play requires **AAB**, not APK, for new apps:

```powershell
cd D:\eazylearning
flutter clean
flutter pub get
flutter build appbundle --release
```

Output file:

```
build/app/outputs/bundle/release/app-release.aab
```

Optional: test a release build on a device first:

```powershell
flutter build apk --release
flutter install --release
```

## 4. Google Play Console setup

1. Go to [Google Play Console](https://play.google.com/console).
2. **Create app** → name: **EazyLearning** → default language → app/game → free.
3. Under **App integrity**, enable **Play App Signing** (recommended default).
4. Complete required **Policy** items (at minimum for internal test):
   - App access (login required — describe test account if needed)
   - Ads declaration (No ads, unless you add them)
   - Content rating questionnaire
   - Target audience
   - Data safety (collects account/phone if you use signup — declare accordingly)
   - Privacy policy URL (required if you collect user data)

### Store listing (can be minimal for internal test)

| Field | Suggested value |
|-------|-----------------|
| App name | EazyLearning |
| Short description | Interactive math & physics lessons for grades 6–10 |
| Full description | Scroll-driven lessons with videos, equations, quizzes, and live graph interactions powered by EazyConcepts. |
| Package name | `com.eazylearning.app` |
| Category | Education |

Upload at least **2 screenshots** (phone) and a **512×512** app icon before promoting beyond draft, if Console asks.

## 5. Upload to Internal testing

1. Play Console → **Testing** → **Internal testing**.
2. **Create new release**.
3. Upload `app-release.aab`.
4. Release name: e.g. `1.0.0 (1)`.
5. Release notes: e.g. `Initial internal test — API login, lessons, graph interactions`.
6. **Review release** → **Start rollout to Internal testing**.

Add testers under **Testers** tab (email list or Google Group). Testers get a link to install from Play Store.

## 6. Version bumps for next releases

Edit `pubspec.yaml`:

```yaml
version: 1.0.1+2   # 1.0.1 = versionName, +2 = versionCode (must increase every upload)
```

Then rebuild the AAB and upload a new internal release.

## App details (reference)

| Item | Value |
|------|--------|
| Package | `com.eazylearning.app` |
| API (production) | `https://eazyconcepts.com` |
| Min permissions | Internet only |
| Current version | `1.0.0+1` |

## Troubleshooting

| Issue | Fix |
|-------|-----|
| `key.properties` not found | Copy from `key.properties.example` and set passwords |
| Upload rejected: debug signing | Ensure `key.properties` exists before `flutter build appbundle --release` |
| Version code already used | Increase the number after `+` in `pubspec.yaml` |
| 64K method limit | Not expected for this app; enable multidex only if Gradle reports it |
