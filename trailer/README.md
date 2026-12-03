# Day-Balance launch trailer

Re-render from the repository root with one command:

```powershell
powershell -ExecutionPolicy Bypass -File trailer/render.ps1
```

Use `-MainOnly` for the two landscape deliverables. On other systems run `python trailer/src/build.py`. Python 3.11+, Pillow and NumPy are required (`python -m pip install -r trailer/requirements.txt`). FFmpeg and ffprobe must be on PATH or unpacked under `trailer/tools`. Roboto and its OFL license are bundled in `assets/fonts`. No app, browser, Figma connection, or generative video service is used.

The outputs are in `out`: main and silent H.264 MP4s, the portrait bonus, the original stereo WAV, JSON probe/audio results, scene previews and contact sheets decoded from the actual finished videos. Encoded video is 30 fps, 1,800 frames, exactly 60 seconds, yuv420p, with a 14 Mbps video target. The main audio is AAC, stereo, 48 kHz, normalized near -18 LUFS. The last 1.5 seconds of picture are still, and the score fades to silence in the final second.

To replace the soundtrack, run `python trailer/src/audio.py` separately or replace `out/original-score.wav` with your own 60-second stereo 48 kHz file, then run `python trailer/src/render.py` (and add `--portrait` for the vertical version). `src/audio.py` synthesizes every sound from oscillators and filtered seeded noise, with no external audio samples.

## Storyboard and asset mapping

| Scene | Seconds | Source PNGs | Video typography |
|---|---|---|---|
| Hook | 0–5 | None | 24 hours. / Where did they go? |
| Problem | 5–11 | None | Study. / Family. / Work. / Rest. / Everything wants your time. |
| Reveal | 11–16 | None | Day-Balance / Plan your day by time, not tasks. |
| Onboarding | 16–26 | 02_register → 04_onboarding_schedule → 05_onboarding_routine → 07_choose_categories → 01_welcome | Tell it your day. / It counts your waking hours. / Make room for your day. |
| Planning | 26–38 | 08_daily_planning → 08_daily_planning_zero_hours_left | Seven categories. / Give each one its hours. / Hours left: 0h 30m → 0h 00m; sequential category chips |
| Timer | 38–49 | 10_active_timer → 11_switch_sheet → 10_active_timer | Start a category. / Life happens. Pause. / Come back. Same minute.; labeled example countdown |
| Balance | 49–54 | 08_daily_planning → 07_choose_categories | Gentle reminders. / Real rest, planned. |
| End | 54–60 | None | Day-Balance / Coming soon to Android. → [website link] |

## Assumptions and limits

- The uploaded set has no sun/moon setup animation, no dedicated paused-state image, and no separate supplied logo. The welcome image supplies the warm setup hold; the real switch confirmation explains retained time; the wordmark is Roboto text. No UI is reconstructed.
- Both authentication images contain validation errors. The real registration image is retained unmodified for its requested two-second appearance.
- All app PNGs are 360 × 800. The renderer uses uniform scale at or below 100%, retaining every edge and all content. Their small UI copy is inherently limited at full-video viewing size; larger exports would improve legibility without upscaling. Screens are neither sharpened nor recolored.
- The seven category chips appear sequentially to satisfy the two-line typography limit. The problem words appear in pairs to allow readable holds. The end-card launch line hands off to the neutral link placeholder so no third line or prohibited third-party brand appears.
- Outside-phone example timer numbers are illustrative. Embedded screenshot timers remain exactly as uploaded. Planning numbers reflect the supplied PNGs rather than inventing allocation states.
- The palette is taken from the Dart style guide: sage #49664D, warm accent #EBD3BC, text #292E28, secondary #62675D, canvas #F8F5EF, surface #FFFCF7. Video typography uses only Roboto, under the bundled SIL Open Font License. Roboto Mono remains part of the immutable source imagery.
- Motion uses smoothstep easing and slow sinusoidal floating. Cross-dissolves and soft pushes are the only transition vocabulary. Light is kept outside the PNGs; no screen sweep obscures or modifies their contents.

`src/qa.py` probes duration, stream formats, frame count, bitrate, loudness, true peak and end silence; decodes the full movie; extracts 22 inspection frames; and verifies copied PNG hashes against the originals when the repository is available. Visual review of those contact sheets is still required after creative changes. Files under `assets/dart` are reference-only and never executed.
