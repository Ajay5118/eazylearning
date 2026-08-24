# Sound assets

Drop short feedback sounds here. The app maps **logical names** (used in lesson JSON)
to files via `lib/core/services/audio_service.dart`.

On startup, the first file that exists for each logical name is used. If a dedicated
clip is missing, a fallback sound is picked automatically.

## Bundled clips

| File | Logical name(s) | When it plays |
|------|-----------------|---------------|
| `correct_answer.wav` | `correct_answer`, `chime` | Quiz / fill-blank / match / sort — correct |
| `wrong_answer.wav` | `wrong_answer`, `thud` | Quiz / fill-blank / match / sort — wrong |
| `lesson_complete.wav` | `lesson_complete`, `reward_jingle` | After finishing a lesson |
| `chapter_complete.wav` | `chapter_complete` | After finishing the last lesson in a chapter |
| `whoosh_soft.mp3` | `whoosh_soft` | Soft step reveal |
| `key_click.mp3` | `key_click`, ticks | Equation / slider ticks |
| `streak.wav` | `streak` | Daily-streak milestone celebration |

`success_chime` (used by sort-steps / tap-to-identify interaction widgets) falls back to
`correct_answer.wav` like `chime` does — there's no dedicated clip for it yet.

After adding or renaming files, do a **full restart** (`flutter run`) so Flutter rebundles assets.

Audio is optional: if nothing can be resolved for a cue, playback is skipped silently.
