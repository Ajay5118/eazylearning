# EazyLearning — Interaction Widgets (Backend Spec)

This document describes how the **Flutter mobile app** expects **interaction steps** from the EazyConcepts API. Share this with backend/content authors when creating or storing lesson step content in Django.

**Production base URL:** `https://eazyconcepts.com`  
**Auth:** JWT (`Authorization: Bearer <access_token>`)

---

## Phase 1 — Equation-driven 2D graphs (recommended)

For the first release, backend can send **simple math/physics equations** instead of full widget params. The app builds the graph and sliders automatically.

### Math — sine / trig wave

Student changes amplitude and frequency; the wave updates live.

```json
{
  "step_type": "interaction",
  "unlock_condition": "interact",
  "content": {
    "widget": "math_graph",
    "caption": "Change A and B to see how the sine wave changes.",
    "equation": "A * sin(B * x)",
    "variables": ["A", "B"],
    "ranges": { "A": [0.5, 2], "B": [1, 4] },
    "xRange": [-6.28, 6.28],
    "yRange": [-2.5, 2.5],
    "variable_labels": { "A": "Amplitude", "B": "Frequency" }
  }
}
```

| Field | Required | Notes |
|-------|----------|-------|
| `equation` or `function` | Yes | Expression using `x` as plot axis. Supports `sin`, `cos`, `tan`, `sqrt`, `PI`, `^`, `*`, `/`, `+`, `-` |
| `variables` | Yes | Slider names (exclude `x`) |
| `ranges` | Yes | `{ "var": [min, max] }` per slider |
| `xRange` | No | Default `[-6.28, 6.28]` |
| `yRange` | No | Default `[-2, 2]` |
| `widget` | No | `math_graph`, `equation_graph`, `sin_wave`, or omit (auto-detected) |

### Physics — projectile motion

Student changes launch angle θ and speed v; trajectory updates.

```json
{
  "step_type": "interaction",
  "unlock_condition": "interact",
  "content": {
    "widget": "physics_projectile",
    "caption": "Adjust θ and v to see the path change.",
    "interaction_kind": "physics_projectile",
    "variables": ["theta", "v"],
    "ranges": {
      "theta": [15, 75],
      "v": [10, 30],
      "g": [9.8, 9.8]
    },
    "xRange": [0, 80],
    "yRange": [0, 25],
    "variable_labels": { "theta": "θ", "v": "v" },
    "variable_units": { "theta": "°", "v": "m/s" }
  }
}
```

Default equations (if `x_equation` / `y_equation` omitted):

- `x(t) = v * cos(deg(theta)) * t`
- `y(t) = v * sin(deg(theta)) * t - 0.5 * g * t * t`

Use `deg(theta)` because θ sliders are in **degrees**. Parameter `t` is time (seconds); `parameter_range` defaults to `[0, 5]`.

### Math — coordinate plane (Class 10 / AP)

Plot points, draw animated line segments, and explore distance between two points on a Cartesian grid.

**Plot a point** — student enters (x, y) or drags the point:

```json
{
  "step_type": "interaction",
  "unlock_condition": "interact",
  "content": {
    "widget": "coordinate_geometry",
    "caption": "Enter (8, 9) or drag the point on the plane.",
    "interaction_kind": "coordinate_plane",
    "mode": "point",
    "xRange": [-10, 10],
    "yRange": [-10, 10],
    "points": [
      { "id": "P", "label": "P", "x": 0, "y": 0, "draggable": true }
    ],
    "showGrid": true,
    "showSegment": false,
    "allowInput": true,
    "animateOnChange": true
  }
}
```

**Line segment** — animated segment from A to B:

```json
{
  "step_type": "interaction",
  "unlock_condition": "interact",
  "content": {
    "widget": "line_segment",
    "caption": "Draw the segment from (1, 2) to (5, 6).",
    "interaction_kind": "line_segment",
    "mode": "segment",
    "xRange": [-2, 8],
    "yRange": [-2, 8],
    "points": [
      { "id": "A", "label": "A", "x": 1, "y": 2, "draggable": true },
      { "id": "B", "label": "B", "x": 5, "y": 6, "draggable": true, "color": "#8C48CD" }
    ],
    "showGrid": true,
    "showSegment": true,
    "allowInput": true,
    "animateOnChange": true
  }
}
```

| Field | Required | Default | Notes |
|-------|----------|---------|-------|
| `mode` | No | `"point"` | `"point"`, `"segment"`, or `"two_points"` |
| `xRange` | No | `[-10, 10]` | X-axis bounds `[min, max]` |
| `yRange` | No | `[-10, 10]` | Y-axis bounds `[min, max]` |
| `points` | No | mode-dependent | Array of point objects (see below) |
| `showGrid` | No | `true` | Draw unit grid and axes |
| `showSegment` | No | `true` for segment/two_points | Animated line between first two points |
| `showDistance` | No | `true` for `two_points` | Show distance label using distance formula |
| `allowInput` | No | `true` | Show coordinate text fields + action button |
| `animateOnChange` | No | `true` | Animate segment draw / point pop on change |

**Point object** (each entry in `points[]`):

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| `id` | `string` | No | Stable id for drag hit-testing. Default `P0`, `P1`, … |
| `label` | `string` | No | Label on plane. Defaults to `id` |
| `x` | `number` | No | X-coordinate. Default `0` |
| `y` | `number` | No | Y-coordinate. Default `0` |
| `draggable` | `boolean` | No | Default `true` |
| `color` | `string` | No | Hex color, e.g. `"#8C48CD"` |

For **full control**, send explicit `params` instead of the Phase-1 shorthand:

```json
{
  "content": {
    "widget": "CoordinateGeometryWidget",
    "params": {
      "mode": "two_points",
      "points": [
        { "id": "A", "x": 1, "y": 2 },
        { "id": "B", "x": 4, "y": 6, "color": "#8C48CD" }
      ],
      "showDistance": true
    }
  }
}
```

### Custom parametric path

```json
{
  "content": {
    "equations": {
      "x": "v * cos(deg(theta)) * t",
      "y": "v * sin(deg(theta)) * t - 0.5 * g * t * t"
    },
    "variables": ["theta", "v", "g"],
    "ranges": { "theta": [15, 75], "v": [10, 30], "g": [9.8, 9.8] },
    "parameter_range": [0, 5],
    "xRange": [0, 80],
    "yRange": [0, 25]
  }
}
```

### Widget aliases (Phase 1)

| Backend `widget` | App behavior |
|------------------|--------------|
| `math_graph`, `equation_graph`, `sin_wave`, `graph_2d` | Cartesian y = f(x) |
| `physics_projectile`, `projectile`, `physics_graph` | Parametric trajectory |
| `coordinate_geometry`, `coordinate_plane`, `plot_point`, `line_segment`, `CoordinateGeometryWidget` | Coordinate plane — plot points, segments, distance |
| *(omit widget)* + `equation` | Auto → graph |
| *(omit widget)* + `interaction_kind: physics_projectile` | Auto → projectile graph |

Full `params` (see §4) still works for advanced cases.

---

## 1. How interaction steps are loaded

Interactions are **data-driven**. The backend does **not** need a new API route per widget.

```
GET /api/lessons/{lesson_id}/          → step stubs (no content)
GET /api/steps/{step_id}/              → full step JSON (includes content)
POST /api/progress/                    → student completed / viewed step
```

### Step stub (in lesson detail)

```json
{
  "id": 13,
  "order": 3,
  "step_type": "interaction",
  "unlock_condition": "interact"
}
```

### Full step (from step detail endpoint)

```json
{
  "id": 13,
  "order": 3,
  "step_type": "interaction",
  "unlock_condition": "interact",
  "content": {
    "widget": "GraphPlotterWidget",
    "caption": "Drag n along the number line.",
    "params": {
      "variables": ["n"],
      "ranges": { "n": [-5, 5] },
      "curves": [
        { "function": "0", "color": "#1D9E75", "label": "number line" }
      ],
      "xRange": [-6, 6],
      "markers": [
        { "type": "vline", "x": "n", "color": "#8C48CD" },
        { "type": "point", "x": "n", "y": "0", "color": "#FDC333" }
      ]
    },
    "haptic": "buzz_on_drag",
    "sound": "tick_per_unit"
  }
}
```

The app maps `step_type` → renderer, `content.widget` → Flutter widget, `content.params` → widget configuration.

---

## 2. Interaction step — required fields

| Field | Location | Required | Description |
|-------|----------|----------|-------------|
| `step_type` | step root | Yes | Must be `"interaction"` |
| `order` | step root | Yes | 1-based position in lesson |
| `unlock_condition` | step root | Yes | Usually `"interact"` for interaction steps |
| `content.widget` | content | Yes | Widget identifier (see §3) |
| `content.params` | content | Yes | JSON object — schema depends on widget |
| `content.caption` | content | No | Short instruction shown above the widget |
| `content.haptic` | content | No | Haptic pattern name on first interaction |
| `content.sound` | content | No | Sound effect name on interaction ticks |

### Unlock conditions

| Value | Meaning |
|-------|---------|
| `scroll` | Next step unlocks when student scrolls to bottom |
| `interact` | Next step unlocks after meaningful interaction with widget |
| `answer_correct` | Next step unlocks only after correct quiz answer (use on `quiz` steps) |

For interaction steps, use **`interact`** unless the product team specifies otherwise.

---

## 3. Supported widgets (registry)

Use the **canonical name** in new content. Aliases are accepted for backward compatibility.

| Canonical `widget` | Aliases | Use case |
|--------------------|---------|----------|
| `GraphPlotterWidget` | `graph_plotter`, `number_line` | Graphs, number lines, calculus/physics plots |
| `DualSliderWidget` | `dual_slider` | Formula explorer with 1–N sliders |
| `FractionVisualizer` | — | Numerator/denominator pie chart |
| `ProjectileSimulator` | — | Physics projectile motion |
| `CylinderExplorer3D` | — | 3D cylinder volume explorer |
| `DraggableBlocksWidget` | — | Drag number blocks into a basket |
| `CoordinateGeometryWidget` | `coordinate_geometry`, `coordinate_plane`, `plot_point`, `line_segment` | AP / Class 10 coordinate plane |

If an unknown `widget` is sent, the app shows a placeholder but **progress still works** (student can tap “Mark as explored”).

---

## 4. Widget `params` schemas

All keys below use **snake_case** inside `params` where shown. Store `params` as a JSON object in the step’s `content` field in Django.

---

### 4.1 `GraphPlotterWidget`

Plots one or more curves **y = f(x)** with optional sliders and markers.

#### Params

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| `variables` | `string[]` | No | Slider variable names. Empty = static graph (tap to continue) |
| `ranges` | `object` | If variables set | Map each variable → `[min, max]` |
| `xRange` | `[number, number]` | No | X-axis bounds. Default `[-10, 10]` |
| `curves` | `object[]` | No* | Multiple curves (preferred) |
| `function` | `string` | No* | Single curve formula (legacy) |
| `label` | `string` | No | Label for single-curve mode |
| `markers` | `object[]` | No | Overlays: points, vertical/horizontal lines |

\* Provide either `curves[]` **or** `function` (single curve).

#### Curve object

```json
{ "function": "x * x", "color": "#FDC333", "label": "f(x)" }
```

#### Marker object

| `type` | Required keys | Description |
|--------|---------------|-------------|
| `point` | `x`, `y` | Dot at (x, y); values can be formulas using slider vars |
| `vline` | `x` | Vertical line at x |
| `hline` | `y` | Horizontal line at y |

Optional: `color` (hex string, e.g. `"#8C48CD"`).

#### Formula syntax

Formulas are plain math strings parsed by the app:

- Variables: `x`, `m`, `b`, `n`, etc.
- Operators: `+`, `-`, `*`, `/`, `^` (power)
- Constants: `PI` (π)
- Parentheses supported: `(2 + 3) * 4`

Examples: `"m * x + b"`, `"x * x"`, `"0"`, `"PI * r * r * h"`

#### Example — number line

```json
{
  "widget": "GraphPlotterWidget",
  "caption": "Drag n along the number line.",
  "params": {
    "curves": [
      { "function": "0", "color": "#1D9E75", "label": "number line" }
    ],
    "variables": ["n"],
    "ranges": { "n": [-5, 5] },
    "xRange": [-6, 6],
    "markers": [
      { "type": "vline", "x": "n", "color": "#8C48CD" },
      { "type": "point", "x": "n", "y": "0", "color": "#FDC333" }
    ]
  }
}
```

#### Example — two curves + sliders

```json
{
  "widget": "GraphPlotterWidget",
  "caption": "Move m and b to see the tangent line change.",
  "params": {
    "curves": [
      { "function": "x * x", "color": "#FDC333", "label": "f(x)" },
      { "function": "m * x + b", "color": "#8C48CD", "label": "Tangent" }
    ],
    "variables": ["m", "b"],
    "ranges": { "m": [-4, 4], "b": [-4, 4] },
    "xRange": [-5, 5]
  }
}
```

---

### 4.2 `DualSliderWidget`

One slider per variable; live numeric output from a formula.

#### Params

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| `variables` | `string[]` | Yes | Slider names, e.g. `["p", "q"]` |
| `ranges` | `object` | Yes | Each variable → `[min, max]` |
| `formula` | `string` | Yes | Formula using variable names (see §4.1) |
| `output` | `string` | No | Label above result. Default `"Result"` |
| `unit` | `string` | No | Unit suffix, e.g. `"m"`, `"cm³"` |

#### Example

```json
{
  "widget": "DualSliderWidget",
  "caption": "Change p and q — see the rational value p/q.",
  "params": {
    "variables": ["p", "q"],
    "ranges": { "p": [1, 12], "q": [1, 9] },
    "formula": "p / q",
    "output": "Value",
    "unit": ""
  }
}
```

#### Example — cylinder volume

```json
{
  "widget": "DualSliderWidget",
  "caption": "Change radius and height.",
  "params": {
    "variables": ["r", "h"],
    "ranges": { "r": [1, 10], "h": [1, 20] },
    "formula": "PI * r * r * h",
    "output": "Volume",
    "unit": "cm³"
  }
}
```

---

### 4.3 `FractionVisualizer`

Animated pie chart; student adjusts numerator and denominator.

#### Params

| Key | Type | Required | Default | Description |
|-----|------|----------|---------|-------------|
| `max_denominator` | `integer` | No | `12` | Maximum denominator on slider |

#### Example

```json
{
  "widget": "FractionVisualizer",
  "caption": "Slide to build a fraction and watch the pie fill.",
  "params": { "max_denominator": 12 }
}
```

---

### 4.4 `ProjectileSimulator`

Projectile motion with angle and velocity sliders; shows range and max height.

#### Params

| Key | Type | Required | Default | Description |
|-----|------|----------|---------|-------------|
| `gravity` | `number` | No | `9.8` | g in m/s² |

#### Example

```json
{
  "widget": "ProjectileSimulator",
  "caption": "Set the angle and speed — watch the arc fly.",
  "params": { "gravity": 9.8 }
}
```

---

### 4.5 `CylinderExplorer3D`

Interactive 3D-style cylinder; student rotates and adjusts radius/height.

#### Params

| Key | Type | Required | Default | Description |
|-----|------|----------|---------|-------------|
| `r` | `number` | No | `3` | Initial radius |
| `h` | `number` | No | `5` | Initial height |
| `ranges.r` | `[number, number]` | No | `[1, 10]` | Radius slider range |
| `ranges.h` | `[number, number]` | No | `[1, 20]` | Height slider range |

#### Example

```json
{
  "widget": "CylinderExplorer3D",
  "caption": "Rotate it, then change r and h — watch the volume react.",
  "params": {
    "r": 3,
    "h": 5,
    "ranges": { "r": [1, 10], "h": [1, 20] }
  }
}
```

---

### 4.6 `DraggableBlocksWidget`

Drag numbered blocks into a basket; running total updates.

#### Params

| Key | Type | Required | Default | Description |
|-----|------|----------|---------|-------------|
| `blocks` | `integer[]` | No | `[1,2,3,4,5]` | Block values shown |
| `operation` | `string` | No | `"add"` | `"add"` or `"subtract"` |

#### Example

```json
{
  "widget": "DraggableBlocksWidget",
  "caption": "Drag blocks into the basket and count the total.",
  "params": {
    "blocks": [1, 1, 2, 2, 3],
    "operation": "add"
  }
}
```

---

### 4.7 `CoordinateGeometryWidget`

Interactive Cartesian plane for plotting points, drawing line segments, and exploring distance.

#### Params

| Key | Type | Required | Default | Description |
|-----|------|----------|---------|-------------|
| `mode` | `string` | No | `"point"` | `"point"`, `"segment"`, or `"two_points"` |
| `xRange` | `[number, number]` | No | `[-10, 10]` | X-axis bounds |
| `yRange` | `[number, number]` | No | `[-10, 10]` | Y-axis bounds |
| `points` | `object[]` | No | See modes | Point definitions (id, label, x, y, draggable, color) |
| `showGrid` | `boolean` | No | `true` | Unit grid and axes |
| `showSegment` | `boolean` | No | `true` except point mode | Animated segment between first two points |
| `showDistance` | `boolean` | No | `true` for `two_points` | Distance formula label |
| `allowInput` | `boolean` | No | `true` | Coordinate input fields |
| `animateOnChange` | `boolean` | No | `true` | Animate on drag or input |

#### Example — plot point (8, 9)

```json
{
  "widget": "CoordinateGeometryWidget",
  "caption": "Enter (8, 9) or drag the point.",
  "params": {
    "mode": "point",
    "xRange": [-10, 10],
    "yRange": [-10, 10],
    "points": [{ "id": "P", "label": "P", "x": 0, "y": 0, "draggable": true }],
    "showGrid": true,
    "showSegment": false,
    "allowInput": true,
    "animateOnChange": true
  }
}
```

#### Example — segment (1, 2) to (5, 6)

```json
{
  "widget": "line_segment",
  "caption": "Draw the segment from (1, 2) to (5, 6).",
  "params": {
    "mode": "segment",
    "xRange": [-2, 8],
    "yRange": [-2, 8],
    "points": [
      { "id": "A", "label": "A", "x": 1, "y": 2, "draggable": true },
      { "id": "B", "label": "B", "x": 5, "y": 6, "draggable": true, "color": "#8C48CD" }
    ],
    "showGrid": true,
    "showSegment": true,
    "allowInput": true,
    "animateOnChange": true
  }
}
```

---

## 5. Progress reporting (all interaction types)

When the student **interacts** with a widget, the app unlocks the next step locally, then calls:

```http
POST /api/progress/
Authorization: Bearer <access_token>
Content-Type: application/json

{
  "step_id": 13,
  "completed": true,
  "time_spent_seconds": 45
}
```

| Field | Description |
|-------|-------------|
| `step_id` | Backend step ID from lesson stubs |
| `completed` | `true` when unlock condition met; `false` if only viewed |
| `time_spent_seconds` | Time on step before leaving |

**Important:** The backend does **not** receive slider values, coordinates, or block placements today. Only step-level completion is synced.

This endpoint is **idempotent** — safe to retry.

---

## 6. Adding a new widget (future)

When product adds a new interactive widget:

### Backend / content team

1. Agree on a **stable widget id** (PascalCase), e.g. `"AngleProtractorWidget"`.
2. Document the **`params` JSON schema** (add a new § to this file).
3. Store steps with `step_type: "interaction"` and the new `content.widget` + `content.params`.
4. **No new REST endpoint** is required.

### Mobile team

1. Implement the Flutter widget with `WidgetName.fromParams(Map params)`.
2. Register it in the app’s interaction switch.
3. Optionally add aliases in the API mapper.

### Optional future extension (analytics)

If you later need detailed interaction data (e.g. final slider values), extend progress POST:

```json
{
  "step_id": 13,
  "completed": true,
  "time_spent_seconds": 45,
  "interaction_data": { "final_n": 3, "moves": 12 }
}
```

The app can send this; backend may store as JSON. **Not implemented yet** — coordinate before relying on it.

---

## 7. Other step types (quick reference)

For full lesson authoring, interactions usually appear after theory/video/equation and before quiz/summary.

| `step_type` | `unlock_condition` | Key `content` fields |
|-------------|-------------------|----------------------|
| `theory` | `scroll` | `title`, `body`, `points[]`, optional `image` |
| `video` | `interact` | `url` (CDN mp4) |
| `youtube` | `interact` | `youtube_id` or treat as video Short |
| `equation` | `scroll` | `equation`, `latex`, `caption`, `animation` |
| `interaction` | `interact` | `widget`, `params`, `caption` |
| `quiz` | `answer_correct` | `questions[]` with `input_type`, `choices`, `answer` |
| `summary` | `scroll` | `key_takeaway`, `points[]`, `next_lesson_id` |
| `image` | `scroll` | `url`, `caption`, `alt` |

### Quiz answer format

- `multiple_choice`: `answer` is **0-based index** into `choices[]`
- `number_pad`: `answer` is a **number**; optional `tolerance` for decimals

Quiz answers are submitted separately:

```http
POST /api/progress/quiz/
{ "step_id": 14, "question_index": 0, "selected_answer": 1 }
```

---

## 8. Canonical lesson flow

Typical step order in a lesson:

```
theory → video/youtube → equation → interaction → quiz → summary
```

Not every lesson needs every type. Order is defined by `order` on each step.

---

## 9. Validation checklist for content authors

Before publishing an interaction step in Django admin / CMS:

- [ ] `step_type` is `"interaction"`
- [ ] `unlock_condition` is `"interact"`
- [ ] `content.widget` matches a name in §3
- [ ] `content.params` matches the schema for that widget (§4)
- [ ] Every variable in `ranges` appears in `variables` (GraphPlotter / DualSlider)
- [ ] Formula strings use supported syntax (§4.1)
- [ ] Colors are hex strings like `"#FDC333"` when used
- [ ] Step is linked to lesson with correct `order`

---

## 10. Reference files in repo

| File | Purpose |
|------|---------|
| `assets/content/demo_api.json` | Example payloads for all step types |
| `assets/content/math/number_systems.json` | Real GraphPlotter + DualSlider examples |
| `lib/core/api/api_step_mapper.dart` | API → app model mapping |
| `lib/widgets/steps/interaction_step.dart` | Widget dispatch registry |

---

## 11. Contact / versioning

- **Schema version:** 1.0  
- **App:** EazyLearning Flutter (Grades 6–10)  
- **Last updated:** June 2026  

When adding widgets or changing `params` shapes, update this document and notify the mobile team so they can register the widget in the app.
