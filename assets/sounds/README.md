# Sound assets

Drop short feedback sounds here. The app maps **logical names** (used in lesson JSON)
to files via `lib/core/services/audio_service.dart`.

On startup, the first file that exists for each logical name is used. If a dedicated
clip is missing, a fallback sound is picked automatically.

## Currently bundled

| File | Used as fallback for |
|------|----------------------|
| `whoosh_soft.mp3` | `whoosh_soft`, `chime`, `reward_jingle`, `unlock_chime` |
| `key_click.mp3` | `key_click`, `tick_per_token`, `tick_per_unit`, `thud`, `friction` |

## Optional dedicated files (auto-detected when added)

| Logical name | Preferred file | Used for |
|--------------|----------------|----------|
| `whoosh_soft` | `whoosh_soft.mp3` | Theory step reveal |
| `key_click` | `key_click.mp3` | Equation token tick |
| `tick_per_token` | `tick.mp3` | Equation / token haptic |
| `tick_per_unit` | `tick.mp3` | Slider / block unit tick |
| `chime` | `chime.mp3` | Correct quiz answer |
| `thud` | `thud.mp3` | Wrong quiz answer |
| `reward_jingle` | `reward_jingle.mp3` | Lesson summary |
| `unlock_chime` | `unlock_chime.mp3` | Next step unlocked |
| `friction` | `friction.mp3` | 3D object rotation |

Add any of the optional files above with these exact names — no code changes needed.
After adding files, do a **full restart** (`flutter run`) so Flutter rebundles assets.

Audio is optional: if nothing can be resolved for a cue, playback is skipped silently.
