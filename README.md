# eazylearning

An interactive, scroll-driven learning platform for Grades 1–12 (Mathematics & Physics),
built with Flutter. Lessons are consumed like vertical, educational "Shorts": each scroll
reveals the next idea, and steps stay locked until you interact, answer, or scroll.

**Phase 1 is fully offline and backend-free** — all content is bundled JSON. The data layer
is hidden behind a single `ContentService` abstraction, so swapping JSON for a Django REST
API later means changing exactly one class.

## Run it

```bash
flutter pub get
flutter run
```

Audio is optional. If no files are present in `assets/sounds/`, sound cues are silently
skipped and everything else still works. See `assets/sounds/README.md` for the file map.

```bash
flutter test       # runs the formula-evaluator tests
flutter analyze    # static analysis
```

## Core UX — the lesson feed

A lesson is a list of full-viewport **steps** rendered in a vertical, snap-scrolling
`PageView`. Forward scrolling is gated by each step's `unlock_condition`:

| Condition         | Unlocks when…                          |
|-------------------|----------------------------------------|
| `scroll`          | the step is revealed                   |
| `interact`        | the student manipulates the widget     |
| `answer_correct`  | the quiz is answered correctly (or hint)|

Back-scroll is always free. Progress, mastery and per-step timestamps persist to Hive.

## Architecture

```
lib/
├── main.dart                  # async service init + provider overrides
├── app/                       # theme + GoRouter
├── core/
│   ├── models/                # Subject→Module→Chapter→Lesson→LessonStep (union)
│   ├── services/
│   │   ├── content_service.dart   # ← the ONLY migration point (JSON ↔ API)
│   │   ├── progress_service.dart  # Hive-backed mastery/progress
│   │   ├── audio_service.dart     # graceful, preloaded SFX
│   │   └── haptic_service.dart    # rich patterns + graceful fallback
│   ├── providers/             # Riverpod wiring
│   └── utils/formula.dart     # dependency-free expression evaluator
├── features/
│   ├── home/                  # subject + module/chapter/lesson browser
│   ├── lesson_feed/           # snap-scroll engine, unlock controller, dispatcher
│   └── progress/              # mastery dashboard
└── widgets/
    ├── steps/                 # visual | equation | interaction | quiz | summary
    └── interactive/           # Cylinder3D, DualSlider, Graph, Projectile, etc.
```

### Migration-ready content service

Every screen depends on the `ContentService` interface via Riverpod — never on JSON
directly. Phase 2 swaps the provider's implementation:

```dart
// core/providers/providers.dart
final contentServiceProvider = Provider<ContentService>((ref) {
  return JsonContentService();      // Phase 1
  // return ApiContentService();    // Phase 2 — nothing else changes
});
```

## Content schema

Content lives in `assets/content/`, indexed by `manifest.json`:

```
assets/content/
├── manifest.json              # subjects → list of content files
├── math/{geometry,arithmetic,fractions,algebra}.json
└── physics/kinematics.json
```

Each file is a `Subject` with `modules → chapters → lessons → steps`. A step's `content`
names the Flutter widget to render plus its params, haptic and sound profiles. See
`assets/content/math/geometry.json` ("Volume of a Cylinder") for the canonical example.

## Mastery logic

`Lesson score = correct quiz answers / total quiz steps × 100`. A lesson is **complete**
when the score meets its `mastery_threshold` (default 80).

## Implementation notes / decisions

- **Models are hand-written immutable classes** (not Freezed) to keep the build
  `build_runner`-free; the JSON union dispatch lives in `LessonStep.fromJson`.
- **The 3D cylinder uses `CustomPainter`** (the spec's stated alternative to `flutter_gl`)
  so it renders offline on every platform with no native GL dependency.
- Sound/haptics are **globally toggleable** (home → settings) and **degrade gracefully**.
