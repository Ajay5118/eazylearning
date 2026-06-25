# eazylearning Architecture Overview

This document provides a technical overview of the eazylearning Flutter application.

## Table of Contents
- [Project Overview](#project-overview)
- [Tech Stack](#tech-stack)
- [Architecture Overview](#architecture-overview)
  - [State Management](#state-management)
  - [Routing](#routing)
  - [Dependency Injection](#dependency-injection)
- [Data Flow](#data-flow)
- [Directory Structure](#directory-structure)
- [Key Services](#key-services)
- [Key Models](#key-models)
- [Feature Modules](#feature-modules)
- [Platform-Specific Implementation](#platform-specific-implementation)
- [How to Run](#how-to-run)
- [Development Guidelines](#development-guidelines)

## Project Overview

eazylearning is a Flutter-based educational app that delivers interactive lessons in science and mathematics. The app supports offline operation with optional remote API synchronization for content and progress synchronization.

## Tech Stack

- **Framework**: Flutter (Dart)
- **State Management**: Flutter Riverpod (Provider & StateNotifier)
- **Routing**: GoRouter
- **Dependency Injection**: Riverpod Providers
- **Local Persistence**: SharedPreferences (via ProgressService)
- **Networking**: dart:http (via EazyConcepts API)
- **Platform Services**: 
  - Audio: just_audio / audioplayers (wrapped in AudioService)
  - Haptics: device_info_plus & vibration (wrapped in HapticService)
- **Firebase**: Firebase Core (for future enhancements, currently optional)
- **Build**: Standard Flutter tooling

## Architecture Overview

### State Management

The app uses Flutter Riverpod for state management. Key providers include:

- **Providers for Services** (`lib/core/providers/providers.dart`):
  - `progressServiceProvider` - Handles local progress persistence (shared preferences)
  - `audioServiceProvider` - Manages audio playback
  - `hapticServiceProvider` - Manages haptic feedback
  - `authServiceProvider` - Handles authentication (Firebase Auth optional)
  - `contentServiceProvider` - Abstracts content loading (local JSON or remote API)
  - `eazyConceptsApiProvider` - Provides API client when remote mode enabled
  - `remoteProgressSyncProvider` - Syncs progress with remote backend
- **StateNotifiers**:
  - `AuthController` - Wraps auth service state (login status, profile completeness)
  - `SettingsController` - Manages user settings (sound, haptics, grade band) and persists them via ProgressService
- **FutureProviders**:
  - `catalogProvider` - Loads the full subject catalog
  - `lessonProvider`, `subjectProvider`, `chaptersForSubjectProvider`, etc. - Load specific entities by ID
  - `schoolsProvider`, `gradesProvider` - Fetch metadata from remote API (if enabled)

### Routing

Navigation is handled by GoRouter (`lib/app/router.dart`). Key routes:

- `/splash` - SplashScreen (app initialization)
- `/login` - LoginScreen
- `/signup` - SignupScreen
- `/home` - HomeScreen (tabbed interface via MainScaffold)
- `/subjects` - SubjectsScreen
- `/modules` - ModulesScreen
- `/chapters` - ChaptersScreen
- `/lessons` - LessonsScreen
- `/lesson-feed` - LessonFeedScreen (interactive lesson player)
- `/profile` - ProfileScreen

Redirect logic ensures users are authenticated and have a profile before accessing protected routes.

### Dependency Injection

All services and providers are declared in `lib/core/providers/providers.dart`. Instances are overridden in `main.dart` after async initialization (Firebase, ProgressService, AuthService, AudioService, HapticService). This ensures that providers have ready-to-use implementations.

## Data Flow

1. **App Startup** (`main.dart`):
   - Initialize Firebase (if `USE_REMOTE_API=true`).
   - Initialize `ProgressService` (loads local progress from SharedPreferences).
   - Initialize `AuthService` (checks Firebase auth state).
   - Initialize `AudioService` and `HapticService`.
   - Override providers with ready instances.
   - Launch `EazyLearningApp`.

2. **Content Loading**:
   - UI widgets (e.g., `SubjectsScreen`) watch `catalogProvider` (FutureProvider<List<Subject>>).
   - `ContentService` implementation (either `JsonContentService` for local JSON or `ApiContentService` for remote) fetches data.
   - Local JSON assets are stored in `lib/assets/` (not shown in listing but assumed).
   - Remote API uses `EazyConceptsApi` (generated client) with auth token from `AuthService`.

3. **Lesson Playback**:
   - Navigating to `/lesson-feed/:lessonId` triggers `lessonProvider` to load the lesson.
   - `LessonFeedScreen` uses `stepRenderer` to display each step (theory, video, interaction, quiz, etc.).
   - Interactive steps use specialized widgets (e.g., `ProjectileSimulator`, `CylinderExplorer3D`, `DualSliderWidget`) that may leverage services (audio, haptic).
   - Progress is updated via `ProgressService` (completion flags, scores) and optionally synced via `RemoteProgressSync`.

4. **Settings & Preferences**:
   - Modified via `SettingsController` (StateNotifier) which updates `ProgressService` and notifies audio/haptic services.
   - Persisted automatically via `ProgressService`.

5. **Authentication (Optional)**:
   - When `USE_REMOTE_API=true`, Firebase Auth is used.
   - Auth state is monitored via `authControllerProvider`.
   - Guarded routes redirect to `/login` if not authenticated.

## Directory Structure

```
lib/
├── app/                 # App-level configuration (router, theme, colors)
├── core/                # Core utilities, services, models, config, providers
│   ├── api/             # API client and mappers
│   ├── config/          # Feature flags (USE_REMOTE_API)
│   ├── constants/       # Grade bands, etc.
│   ├── models/          # Data classes (Subject, Module, Chapter, Lesson, LessonStep, UserProfile, etc.)
│   ├── services/        # Service abstractions (AuthService, ProgressService, AudioService, HapticService, ContentService, etc.)
│   ├── utils/           # Helper utilities (equation latex, formula, json_coerce, lesson_navigation, grade_band, youtube_video)
│   └── providers/       # Riverpod providers and state notifiers
├── features/            # Feature-specific screens and widgets
│   ├── auth/            # Login, signup, auth UI components
│   ├── browse/          # Subject/module/chapter/lesson listing screens
│   ├── home/            # Home screen (tabbed navigation)
│   ├── lesson_feed/     # Lesson player UI and step rendering
│   ├── profile/         # User profile screen
│   ├── shell/           # MainScaffold (bottom navigation wrapper)
│   └── splash/          # Splash screen
├── widgets/             # Reusable UI components
│   ├── browse/          # Lesson path painter, etc.
│   ├── common/          # Shimmer loading, tap scale, staggered item
│   ├── interactive/     # Interactive widgets (projectile simulator, cylinder explorer, graph plotter, draggable blocks, dual slider, fraction visualizer, etc.)
│   └── steps/           # Lesson step UI components (theory, video, quiz, interaction, equation, summary, etc.)
└── main.dart            # App entry point
```

### Key Services

| Service | Responsibility |
|---------|----------------|
| `AuthService` | Handles Firebase authentication (sign-in, sign-out, user profile). |
| `ProgressService` | Persists user progress (lesson completion, scores, settings) using SharedPreferences. |
| `AudioService` | Plays background audio/sound effects; respects global mute setting. |
| `HapticService` | Triggers haptic feedback; respects global haptic setting. |
| `ContentService` (abstract) | Loads educational content (catalog, lessons, chapters, etc.). |
| `JsonContentService` | Loads content from local JSON assets (offline mode). |
| `ApiContentService` | Loads content from remote EazyConcepts API (requires auth). |
| `RemoteProgressSync` | Synchronizes local progress with remote backend (when online). |
| `EazyConceptsApi` | Generated Dart client for the remote REST API. |

### Key Models

| Model | Description |
|-------|-------------|
| `Subject` | Top-level category (e.g., Physics, Mathematics). |
| `Module` | Subdivision within a subject. |
| `Chapter` | Group of lessons within a module. |
| `Lesson` | A complete learning unit with metadata and list of `LessonStep`s. |
| `LessonStep` | Abstract base class for different step types (theory, video, interaction, quiz, etc.). |
| `UserProfile` | Stores user-specific data (grade band, display name, etc.). |
| `LessonProgress` | Tracks completion status and scores for a lesson. |

### Feature Modules

- **Authentication**: Login/Signup screens, optional Firebase integration.
- **Browse**: Hierarchical navigation (Subjects → Modules → Chapters → Lessons).
- **Home**: Bottom navigation bar with tabs for Home, Browse, Learn (Lesson Feed), Profile.
- **Lesson Feed**: Interactive lesson player that renders various step types, handles navigation, and reports progress.
- **Profile**: Displays user info, settings, and sign-out.
- **Splash**: Initializes app and checks auth/status.

### Platform-Specific Implementation

- **Android/iOS/Web/Desktop**: Standard Flutter UI.
- **Platform Services**: 
  - Audio service uses `just_audioplayer` (abstracted to work across platforms).
  - Haptic service uses `vibration` (Android/iOS) and appropriate fallback for web/desktop.
- **Firebase**: Optional; only initialized when `USE_REMOTE_API=true`.

## How to Run

1. **Prerequisites**:
   - Flutter SDK (≥3.0)
   - Dart SDK
   - Android Studio / Xcode / VS Code with Flutter & Dart plugins
   - (Optional) Firebase project if enabling remote API

2. **Configuration**:
   - Set `USE_REMOTE_API` in `lib/core/config/app_config.dart`:
     ```dart
     const bool useRemoteApi = false; // Set true to enable remote API
     ```
   - If `true`, provide a `firebase_options.dart` (generated via Firebase CLI) and ensure Firebase project is configured.

3. **Get Dependencies**:
   ```bash
   flutter pub get
   ```

4. **Run**:
   ```bash
   flutter run
   flutter run
   ```
   (e:
   - **, iOS, macOS, Windows, Linux).

## Development Guidelines

- **State Management**: Prefer Riverpod providers over `StatefulWidget` where possible. Use `StateNotifier` for complex state.
- **UI Components**: Reusable widgets go under `lib/widgets/`. Feature-specific UI stays under `features/`.
- **Services**: Keep service interfaces in `core/services/`. Implementations may be in the same folder or under `features/` if highly coupled.
- **Assets**: Images, icons, Lottie animations, JSON content assets go under `assets/` at the project root (not shown in listing but standard Flutter location).
- **Testing**: Write unit tests for services and providers; widget tests for complex UI; integration tests for critical flows.
- **Platform Checks**: Use `kIsWeb` or `Platform.isIOS/Android/etc.` when accessing platform‑specific APIs.
- **Internationalization**: Not currently implemented; all strings are hard‑coded in English.
- **State Persistence**: All user‑modifiable data (progress, settings) must go through `ProgressService` to ensure persistence and optional sync.

---

*Generated on 2026-06-23 from the eazylearning source tree.*