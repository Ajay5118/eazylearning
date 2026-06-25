# HTML Content Rendering — Change Log

## Overview

Switched lesson content rendering from plain Flutter `Text()` widgets to
`flutter_html` so that the backend can deliver rich formatted text (bold,
italic, lists, links) inside step bodies, key takeaways, and quiz hints.

---

## 1. New Dependency

**`pubspec.yaml`**

```yaml
# HTML rendering for rich lesson content
flutter_html: ^3.0.0-beta.2   # resolves to stable 3.0.0
```

---

## 2. New Files

### `lib/widgets/common/html_content.dart`

A shared wrapper around `flutter_html`'s `Html` widget, pre-styled for the
app's dark lesson background (white text, correct font size, zero margins).

**Usage:**
```dart
HtmlContent(data: '<b>Bold</b> and <i>italic</i> text')
HtmlContent(data: someHtmlString, fontSize: 16)
HtmlContent(data: someHtmlString, color: Colors.white)
```

Supported tags out of the box: `<b>`, `<strong>`, `<i>`, `<em>`, `<p>`,
`<ul>`, `<ol>`, `<li>`, `<br>`.

---

### `lib/core/utils/md_to_html.dart`

Converts the Markdown subset used in backend responses to HTML before
passing to `HtmlContent`.

| Input (Markdown) | Output (HTML) |
|---|---|
| `**bold text**` | `<b>bold text</b>` |
| `*italic text*` | `<i>italic text</i>` |
| `\n` (newline) | `<br>` |

**Usage:**
```dart
HtmlContent(data: mdToHtml(step.body))
```

> Bold must be converted before italic so that `**` is not partially matched
> by the `*` pattern — order matters.

---

## 3. Modified Files

### `lib/core/models/lesson_step.dart` — `TheoryStep`

**Added field:**
```dart
final List<String> latexBlocks;   // e.g. ["W = F \\cdot d \\cdot \\cos\\theta"]
```

Parsed from the `latex_blocks` key in the API response:
```dart
latexBlocks:
    (c['latex_blocks'] as List?)?.map((e) => e.toString()).toList() ?? const [],
```

**Fixed crash — `haptic: false` (boolean from API):**

Before:
```dart
haptic: c['haptic'] as String?,   // throws TypeError when API sends false
```
After:
```dart
haptic: jsonString(c['haptic']),  // returns null safely for any non-string value
```

Same fix applied to `sound`.

---

### `lib/widgets/steps/theory_step.dart`

- `body` → piped through `mdToHtml()` then rendered with `HtmlContent`
- `points` bullet text → rendered with `HtmlContent` (supports inline bold/italic)
- `latexBlocks` → new section rendered with `flutter_math_fork`'s `Math.tex()`
  below the body, one formula per block, horizontally scrollable

---

### `lib/widgets/steps/summary_step.dart`

- `keyTakeaway` → replaced `Text()` with `HtmlContent(fontSize: 22)`

---

### `lib/widgets/steps/quiz_step.dart`

- Hint text inside `_HintArea` → replaced `Text()` with `HtmlContent(fontSize: 15)`

---

## 4. Sample API Payload (Theory Step)

```json
{
  "title": "What is Work?",
  "body": "In physics, **work is done** when a force causes displacement. **Zero work** is done without movement.",
  "points": [
    "Work requires both force and displacement",
    "Force and displacement must share a direction component",
    "Unit of work is Joule (J)"
  ],
  "latex_blocks": ["W = F \\cdot d \\cdot \\cos\\theta"],
  "haptic": false,
  "sound": ""
}
```

**Rendering pipeline for `body`:**
```
API string  →  mdToHtml()  →  HtmlContent  →  flutter_html  →  Flutter widget
"**work**"  →  "<b>work</b>"  →  Html(data:)  →  bold Text
```

---

## 5. Files Changed at a Glance

| File | Change |
|---|---|
| `pubspec.yaml` | Added `flutter_html` |
| `lib/widgets/common/html_content.dart` | **New** — themed HTML renderer |
| `lib/core/utils/md_to_html.dart` | **New** — Markdown → HTML converter |
| `lib/core/models/lesson_step.dart` | Added `latexBlocks`, fixed `haptic`/`sound` bool crash |
| `lib/widgets/steps/theory_step.dart` | Uses `HtmlContent` + `mdToHtml`, renders `latexBlocks` |
| `lib/widgets/steps/summary_step.dart` | Uses `HtmlContent` for key takeaway |
| `lib/widgets/steps/quiz_step.dart` | Uses `HtmlContent` for hint text |