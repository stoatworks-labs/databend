# databend

The raster as a PCM stream through audio effects, as an FFGL **effect** for
Resolume Arena/Avenue: echo, flanger, phaser and pitch shift run on the picture
in scan order, as an audio editor would run them on the file. C++/GLSL, CMake
MODULE → universal `.bundle` (macOS) + Windows `.dll`. MIT.

Read `AGENTS.md` before changing the stream's layout (`Shaders.cpp`, the stream
and display passes), the phaser's window (`Model.h`, `PhaserWindow`), the
control laws or the harness's tolerances.

## Commands (CMake)
- Configure: `cmake -B build -DCMAKE_BUILD_TYPE=Release`
- Fast dev build: add `-DCMAKE_OSX_ARCHITECTURES=arm64`
- Universal (what ships, and what `verify.sh` builds): `cmake -B build-universal -DCMAKE_BUILD_TYPE=Release`
- Build: `cmake --build build --parallel 4`
- Install into Arena: `cmake --install build` — **not run from a session**, it writes
  into `~/Documents/Resolume Arena/Extra Effects`
- Render a frame offline: `./build/dbtest --out /tmp/f.png --size 1920x1080`
- Set anything by name: `--set "Layout=1" --set "Delay Samples=61" --set "Feedback=0.7"`
  (0..1 for sliders, the element index for options, the integer for the counts)
- List parameters, kinds, defaults and ranges: `./build/dbtest --list`
- The exact GLSL the plugin compiles: `./build/dbtest --dump-shaders DIR` (8 files:
  the vertex shader and seven assembled fragment shaders)
- Footage through the real shaders — **`--pipe`**, raw RGBA frames in, raw RGBA frames
  out, with `--size WxH`, `--fps N` (the instants' spacing on the host clock, default
  60; the plugin only compares one SetTime with the last, so under 2000 it changes no
  picture) and an optional `--script` of
  `frame Parameter Name value` cues. A slider ramps between its cues; an option, a
  boolean or an integer STEPS, holding each cue until the next cue's frame. A cue
  naming no parameter exits 2 before any frame; a partial frame at the end of stdin
  ends the stream with exit 0; a failed render or a closed stdout exits 1 (SIGPIPE is
  ignored so a closed stdout is a failed write, not a 141):
  `ffmpeg … -f rawvideo -pix_fmt rgba - | ./build/dbtest --pipe --size 1920x1080 [--script cues.txt] | ffmpeg …`
- The host's habits, any mode: `--repeat N` (1..16) draws every instant N times at one
  SetTime, as Resolume's preview, output and thumbnails do; `--host-clock s|ms|frozen|none`
  sends SetTime in seconds from 0 (default), in milliseconds from 88,113,550 (Arena
  7.29's clock as measured), always 0, or not at all

## Verify
- Everything: `tools/verify.sh` (fresh universal build + glslc + the offline checks +
  every rendered check at 320x180 AND 1280x720 + `--construct` in its own process + a
  pipe once against three times an instant + the --pipe contract + the sweep + the
  bundle and oxbow + the Arena presets, ~3 min). Green ends `all checks passed` with
  44 ok lines
- An echo of a line + k samples lands a line down and k across; padding moves it as the
  stride predicts: `./build/dbtest --echo`
- The nth echo at n·(k, 1) with amplitude m gⁿ: `./build/dbtest --feedback`
- An interleaved delay ≡ 1 (mod 3) puts R's echo in G, G's in B, B's in the next R:
  `./build/dbtest --interleave`
- The flanger's ghost on every line sits at the LFO's value at that stream time:
  `./build/dbtest --flanger`
- The phaser keeps a noise line's energy; the windowed GPU form matches the serial double
  cascade: `./build/dbtest --allpass`
- 8-bit wraps past full scale, 16-bit wraps, float clips: `./build/dbtest --wrap`
- A bar pattern's period is stretched by 1/r inside a grain: `./build/dbtest --pitch`
- The host's habits (v0.1.1, GL): `--repeats` (12 instants, every effect on, drawn three
  times an instant in s and in ms = drawn once, byte for byte, the counter at 12; a
  frozen clock still steps once in 9 draws; no SetTime, every draw counts), `--glstate`
  (default, dirty and buffers hosts, phaser on and off: every item handed back, the
  dirty pictures the default host's)
- `--construct` (GL context, nothing drawn): the process's FIRST constructor under 1 ms
  and no log folder until InitGL. `main()` runs it before anything else makes a
  `Databend`; on its own: `./build/dbtest --construct`
- The checks can fail: `./build/dbtest --negative` (8); one perturbation verbosely:
  `./build/dbtest --echo --perturb 2` (bits in `Model.h`; 128 counts every draw as a
  frame, the LFO counter as v0.1.0 stepped it)
- No GL (what CI runs first): `./build/dbtest --offline` = `--laws --names --window`
- Every rendered check takes `--size WxH`; CI runs them at 320x180 with `--allow-no-gl`
- Shaders through glslc: `tools/check-shaders.sh build/dbtest`
- No dead controls: `python3 tools/sweep.py` (`--size WxH`, `--jobs N`)
- Render cost: `./build/dbtest --bench` (best of three; the GPU is shared, so run it twice)
- What a host sees: `~/Projects/resolume/oxbow/build/oxbow probe build-universal/Databend.bundle`
- The browser demo's shaders are the plugin's, character for character: `python3 demo/tools/check_shaders.py`
  (in verify.sh). The demo's CPU half (`demo/plugin.js`) is a hand port; only a reader checks it.
- Deploy the demo: `cf-run npx wrangler deploy` from the repo root (a push to main also deploys it);
  verify by content: `curl -s 'https://databend-demo.stoatworks-labs.com/?cb=1' | grep -o '<title>[^<]*'`
- The Arena presets are current: verify.sh's "Arena presets" step runs the kit's
  `arena_presets.py build . --check` (kit path overridable with `ARENA_PRESETS_KIT`;
  skipped loudly without the backend checkout)

## Arena presets
- SW Databend (`presets/arena/Video Effects/SW Databend/`) has six, all Arena-only
  (there is no Preset control): Slant Echo, Wrong Colour, Scanline Comb, All-Pass
  Smear, Harsh Wrap, Grain Stretch. Ledger `DB01`
  (`arena_presets_embed(databend_core … DB01)`).
- **`presets/arena.json` is hand-written.** Edit it, then
  `python3 ~/Projects/infrastructure/stoatworks-backend/resolume-presets/arena_presets.py build <worktree>`
  for `presets/arena/**.xml`, compiled in by `cmake/ArenaPresets.cmake`. Commit both:
  the build only embeds the XML. Choices are by option NAME, looked up in
  `presets/arena-schema.json`.
- Echo, Flanger and Phaser are on by default and an unnamed control is written at its
  default, so every preset names all four On switches and switches on only the groups
  it uses.
- `keep`: Mix, Opacity. The About block is never carried.
- `presets/arena-schema.json` is `arena_presets.py harvest <worktree>` against a
  running Arena; redo it when a control changes. `check` and `shots` need Arena
  restarted on the new build.
- `source/ArenaPresets.{h,cpp}` and `cmake/ArenaPresets.cmake` are vendored by the
  kit's `sync.sh`; edit the master. The constructor calls `installBundled`, which
  writes only inside Arena/Avenue, once per process, and never deletes: keep preset
  names stable once shipped.

## Notes
- **The shaders ARE the effects.** Each effect lives once, in GLSL (`Shaders.cpp`);
  the C++ converts sliders to uniforms (`Controls.cpp`), computes the echo's tap
  count and the phaser's window (`Model.h`) and schedules the passes
  (`Databend.cpp`). The harness restates the effects in double from `Model.h`'s
  description and holds the shaders to them.
- **The stream is one stream.** Planar is plane-major (all of R, then G, then B), so a
  delay past a plane's start reads the previous plane; the first lines of G carry
  echoes of the last lines of R. Interleaved is R, G, B per pixel, and every effect
  on it rotates hue (the hue lives at the stream's period-3 frequency).
- **The format decides the zero point.** An unsigned file's silence is black; a signed
  file's (16-bit, float) is mid-grey. The effects run in float and the format
  quantises and wraps or clips once, on export.
- **The phaser is a windowed restart with a proved bound** (`Model.h`), run once per
  chunk of 16 samples into a three-attachment state buffer and continued from there.
  Its window is most of the render cost. No phaser feedback: see AGENTS.md.
- **The LFOs are triangles in stream time** at a nominal 44.1 kHz, with an integer
  period, so their values are exact in float; their phase carries across frames on a
  frame counter, the delay memories do not.
- **Step an LFO counter per host instant, never per draw.** Resolume draws every
  instant 2+ times at one SetTime. From v0.1.1 `SetTimeSupported(true)`, and SetTime
  is read only as a difference from the last call (`NextFrame()`): a step under
  `kRepeatSeconds` (0.0005), not backwards, is a repeat and reuses the last counter,
  for up to `kMaxRepeats` (8) in a row; more is a stopped clock and counts. No
  SetTime at all: every draw counts. The unit never matters, so there is no vote and
  no wall-to-host switch.
- **`HostGLState` (`GLState.h`)** wraps InitGL, ProcessOpenGL and DeInitGL: the host's
  state saved on entry and restored on every return (framebuffers, viewport, clear
  colour, blend/depth/scissor/cull, blend function and equation, program, VAO, array
  buffer, units 0-3 and the active unit, pack/unpack buffers and alignments), and
  blend, depth, scissor and cull off, no pixel buffer bound, for the passes. **A
  picture-sized scissor cuts the planar stream (three planes tall) to its first
  plane.** `--glstate` dirties all of it first.
- **Never call `diag::init` from the constructor** (v0.1.0 ran `mkdir -p` through a
  shell there: 5.5 ms, broken by a quote in `$HOME`). InitGL calls it and the folder is
  made by mkdir(2). The constructor touches no disk; the one exception is the preset
  installer inside Arena/Avenue, whose logger calls `diag::init` itself.
- **The output alpha is max( source alpha, the exported pixel's brightest channel )**:
  the effects move content, and an echo over a transparent area must be visible.
- **Every ffglex `Scoped*` binding clears to 0 on scope exit**; a Scoped binding made
  inside a lambda is gone before the draw. The phaser's passes use raw binds.
- **Parameter names must be unique and 16 characters or under**; every group's Mix is
  its own name (Echo Mix, Flanger Mix, Phaser Mix, Pitch Mix, Mix).
- `SetParamInfo` clamps a STANDARD default into 0..1; `SetParamInfof` reads its default
  out of `params[]`, so fill `params[]` first. Options are mapped by index in
  `Controls.cpp` (an option's range reads back 0..1); the four counts are real
  `FF_TYPE_INTEGER`s with real ranges.
- Override `SetTextParameter` to return FF_SUCCESS for the About block, or no host can
  instantiate the plugin at all.
- `databend_core` is an OBJECT library, not STATIC — the plugin registers itself from a
  file-scope constructor nothing references by name.
- `FFGLScopedFBOBinding.h` is not in the umbrella header; include `<ffglex/FFGLScopedFBOBinding.h>`.
- GLSL reserved words (`packed` among them) are none of our identifiers; `far` and
  `near` are MSVC macros and are none either.
- macOS build must be universal. Verify with `lipo`, never the build log.
- FFGL id is `DB01`, display name `SW Databend`.
- Public at https://github.com/stoatworks-labs/databend, released v0.1.0
  (2026-09-24); v0.1.1 next (the Arena presets and the host fixes).

## Not done yet
- **In Resolume on macOS, only driven through REST**: v0.1.1 loaded in Arena 7.29, all
  six presets listed and recalled exactly (`arena_presets.py check`) and drawn as stills
  (`shots`), never checked moving. Everything numeric is measured offline on macOS,
  plus an `oxbow` load. Footage through `--pipe` only (the defaults were judged on
  Resolume's bundled demo clips that way, and the release video was rendered so).
- Windows: v0.1.0 built by CI and gated in Arena on win-lab (software rendering); see
  AGENTS.md. v0.1.1 on Windows: Arena 7.27.1 on win-lab (Mesa llvmpipe) loaded it with every control as declared and listed and recalled all 6 presets exactly; the gate passed 9 checks and failed none.
- No OpenFX port, no Preset control (the six presets are Arena-only), no audio input.
- No phaser feedback (AGENTS.md says why).
- `StoatworksAbout.h` and `ATTRIBUTIONS.md` are GENERATED by the backend's syncs
  (`sync-about.py`, `sync-attributions.py`); edit the source tables there, not here.

## Diagnostics

`source/Diag.{h,cpp}` — log file only, no crash handler (this runs inside Resolume).
The folder is made (mkdir(2)) by `diag::init`, which InitGL calls, never the
constructor. `DATABEND_LOG_DIR` overrides the folder (`--construct` uses it).

    ~/Library/Logs/databend/databend.YYYY-MM-DD.log        (macOS)
    %LOCALAPPDATA%\databend\logs\databend.YYYY-MM-DD.log   (Windows)
