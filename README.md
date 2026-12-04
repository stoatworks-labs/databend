# databend

> **AI-assisted project.** This codebase was created with [Claude](https://claude.com/claude-code)
> (Anthropic), directed and reviewed by a human author. The effects are measured
> rather than taken on trust: an offline harness drives the real plugin class in a
> headless GL context and reads each claim back out of the picture it made. An echo
> of a line and k samples lands one line down and k across, and moves with the row
> stride when the file has padding, with the whole picture matching the closed form
> to **zero** error; the nth echo sits at n·(k, 1) with amplitude m gⁿ; in an
> interleaved file a delay ≡ 1 (mod 3) puts red's echo in green, green's in blue and
> blue's in the next pixel's red; the flanger's ghost sits where the LFO says on
> every line; the phaser keeps a noise line's energy to 4e-8 of it at 320×180 and
> 1e-7 at 1280×720; and the formats wrap
> and clip where they should. Eight negative controls prove each check can fail. In
> Resolume on macOS it's only been driven through Arena's REST API: v0.1.1 loads in
> Arena 7.29, and its six presets are listed, recalled exactly and drawn there as
> stills on a test picture, never watched moving. On macOS it's also loaded by
> [oxbow](https://github.com/stoatworks-labs/oxbow), which is a real FFGL host but
> isn't Resolume. On Windows v0.1.0 has run in Resolume Arena 7.27.1, on software
> rendering; v0.1.1 on Windows: Arena 7.27.1 on win-lab (Mesa llvmpipe) loaded it with every control as declared and listed and recalled all 6 presets exactly; the gate passed 9 checks and failed none. See [Status](#status).

Databending, live, for [Resolume](https://resolume.com) Arena and Avenue: an FFGL
effect that treats the raster as a PCM stream and runs it through audio effects. It's
the old glitch-art trick of loading a picture into an audio editor and putting an
echo on it, except it happens to your clip while it plays.

![Colour bars through an interleaved 8-bit stream that wraps: every bar's hue rotated by an echo that lands one channel over, the ramp folding back to black past full scale, comb lines from the flanger, ringing from the phaser on the moving bar](docs/hero.png)

<sub>One frame, rendered by `dbtest`, the offline harness, rather than captured from
Resolume. Interleaved, 8-bit, Wrap; an echo four lines and 61 samples down at
0.6 feedback. Every colour in it is a red, green or blue sample that came back
in the wrong slot.</sub>

[![Databend — the frame as a sample stream through audio effects, for Resolume](docs/video-thumb.png)](https://www.youtube.com/watch?v=BnS958HtCHY)

*[Watch it](https://www.youtube.com/watch?v=BnS958HtCHY) (57 seconds):
an echo train marching on a slant and steepening with more samples per delay, Line Padding
leaning it, an interleaved file's ghosts in the wrong colours at 61 samples and the right ones
at 60, the flanger's comb across the scanlines, the phaser's smear parting the planes, 8-bit
Wrap and Clip and a 16-bit file's pastel wraps, the pitch shifter from half to double, and
Columns turning the echo before Mix goes back to the clip. Rendered by the plugin's own harness
over Resolume's bundled demo clips rather than captured from Resolume.*

<!-- downloads:start -->

## Download

**[v0.1.0](https://github.com/stoatworks-labs/databend/releases/tag/v0.1.0)** — prebuilt for macOS and Windows. Pick your platform:

<details>
<summary><b>macOS</b> — Universal (Apple Silicon + Intel)</summary>

| Build | Download | Size |
| --- | --- | --- |
| Universal (Apple Silicon + Intel) · .dmg disk image | [`databend-0.1.0-macos-universal.dmg`](https://github.com/stoatworks-labs/databend/releases/download/v0.1.0/databend-0.1.0-macos-universal.dmg) | 210 KB |
| Universal (Apple Silicon + Intel) · .zip archive | [`databend-macos-universal.zip`](https://github.com/stoatworks-labs/databend/releases/latest/download/databend-macos-universal.zip) | 171 KB |

</details>

<details>
<summary><b>Windows</b> — x64</summary>

| Build | Download | Size |
| --- | --- | --- |
| x64 · .exe installer | [`databend-0.1.0-windows-x86_64-setup.exe`](https://github.com/stoatworks-labs/databend/releases/download/v0.1.0/databend-0.1.0-windows-x86_64-setup.exe) | 220 KB |
| x64 · .zip archive | [`databend-windows-x86_64.zip`](https://github.com/stoatworks-labs/databend/releases/latest/download/databend-windows-x86_64.zip) | 111 KB |

</details>

All builds, checksums and release notes: [github.com/stoatworks-labs/databend/releases](https://github.com/stoatworks-labs/databend/releases).

macOS builds are signed and notarised and open normally. The Windows builds are unsigned, so SmartScreen warns once.

<!-- downloads:end -->

## The one idea

Databending is opening a picture in an audio editor and running audio effects
on it. The editor doesn't see a picture. It sees **one long stream of samples
in the order the file lays them out** (row by row, one plane after another or
R, G, B per pixel, with a row stride that may carry padding), and a delay-line
effect on that stream has no idea where the lines are.

So databend models that stream exactly and runs proper delay-line effects on it.
Everything falls out of the layout, and nothing is drawn:

- **An echo** of D = k·L + m samples (L the line length in samples) comes back k
  lines down and m samples across. With feedback the echoes march down the
  picture on a slant, each one m gᵏ as bright as the last.
- **A flanger** is a delay swept by an LFO in stream time, and stream time *is*
  the scan, so the ghost's offset changes line by line: a comb across the
  scanlines.
- **A phaser** is a cascade of all-pass stages whose coefficient the LFO sweeps.
  An all-pass passes every frequency at unity gain and shifts its phase, so
  smooth content arrives late and edges arrive on time: the picture smears
  rightwards with ringing and keeps its energy.
- **A pitch shifter** resamples the scan in grains with crossfades: inside a
  grain the line is stretched, at the seam it repeats or skips.

**The file layout is part of the mechanism.** In an interleaved RGB stream a
delay that isn't a multiple of three lands one channel's samples in another's
slot, so the echo comes back in the wrong colour, and every effect rotates
hue, because the hue lives at the stream's period-3 frequency. In a planar
stream it doesn't, but a delay past a plane's start reads the previous plane,
so the first lines of green carry echoes of the last lines of red. And the sample
format decides what happens past full scale: an 8-bit unsigned file **wraps**
(the harsh databend look) or clips, a float file clips; an unsigned file's
silence is black, a signed one's is mid-grey.

## Controls

| Group | | |
| --- | --- | --- |
| **Stream** | Layout | Planar (all of R, then G, then B) or Interleaved (R, G, B per pixel) |
| | Line Padding | extra samples on every line, 0 to 255: the row stride, which sets the slant |
| | Direction | Rows or Columns: what a line is |
| | Format | 8-bit unsigned (zero at black), 16-bit signed or Float (zero at mid-grey) |
| | Overflow | Wrap or Clip past full scale, for the integer formats; a float file clips |
| **Echo** | Echo On | |
| | Delay Lines | 0 to 32 lines of the stream |
| | Delay Samples | 0 to 4095 samples on top |
| | Feedback | 0 to 7/8; each echo is this much of the last |
| | Echo Mix | how much of the echo train is added |
| **Flanger** | Flanger On | |
| | Base Delay | 0 to 64 samples |
| | Depth | how far the LFO sweeps the delay, 0 to 64 samples |
| | Rate | 0.05 to 20 Hz in stream time, at the file's nominal 44.1 kHz |
| | Flanger Mix | a crossfade; the comb is deepest at half |
| **Phaser** | Phaser On | |
| | Stages | 2 to 12 all-pass sections |
| | Phaser Rate | the sweep, 0.05 to 20 Hz in stream time |
| | Phaser Depth | how far the pole sweeps down from 0.9 |
| | Phaser Mix | a crossfade; at 1 the picture is pure all-pass and keeps its energy |
| **Pitch** | Pitch On | |
| | Ratio | half to double |
| | Grain | 64 to 4096 samples |
| | Pitch Mix | |
| **Output** | Mix | |

## Presets in Resolume's preset menu

From v0.1.1, Resolume's own preset menu (the dropdown at the top of the effect's
panel) has six presets for SW Databend. Databend has no Preset control, so all six
are Arena-only. Echo, Flanger and Phaser are on by default; each preset switches on
only the groups it uses and turns the rest off, and every control it doesn't
mention goes back to its default, so a preset gives the same picture whatever the
effect was doing before. All six are 8-bit unsigned, Rows, no padding.

- **Slant Echo**: the echo alone, 3 lines + 300 samples, Feedback 0.85 (each echo
  about three quarters of the last) and Echo Mix 0.25. A long train marching down
  the picture on a steep slant. Planar, Clip.
- **Wrong Colour**: Interleaved, the echo alone at 2 lines + 61 samples, Feedback
  0.75, Echo Mix 0.45. Sixty-one is 1 mod 3, so every ghost comes back in the wrong
  colour, and the hue turns. Clip.
- **Scanline Comb**: the flanger alone, 4 samples swept by 64 at about 1.8 Hz, at
  half mix, where the comb is deepest. Planar, Clip.
- **All-Pass Smear**: the phaser alone, twelve stages swept the whole way (Phaser
  Depth 1) at about 0.4 Hz, pure all-pass (Phaser Mix 1): a long rightward smear
  that keeps its energy and parts the planes. Planar, Clip. The heaviest of the six
  to render.
- **Harsh Wrap**: Overflow on Wrap, the default echo (3 lines + 24 samples) at full
  Feedback and full Echo Mix, with the flanger on at its defaults. The sum
  overshoots and folds back to the other end of the range: the harsh databend look.
  Planar.
- **Grain Stretch**: the pitch shifter alone at half (Ratio 0), 512-sample grains,
  Pitch Mix 1: the line stretched inside every grain. Planar, Clip.

`presets/arena.json` has the exact names and values; the
[user guide](docs/USER-GUIDE.md) says what each control does.

There's nothing to install: the first time Arena or Avenue loads Databend, it
writes them into `Documents/Resolume Arena/Presets/Video Effects/SW Databend/`
(Avenue's own folders in Avenue) before Resolume reads that folder. Loaded anywhere
but Resolume, it writes nothing. No preset touches Mix or Arena's Opacity. Databend
only replaces a preset it wrote and you haven't changed: edit one and yours stays,
delete one and it stays gone. Delete the `SW Databend` folder to get them all back,
or set `STOATWORKS_ARENA_PRESETS=off` to stop it writing anything.

## Status

**v0.1.1, and still early days.** v0.1.0 came out on 2026-09-24, built from the
fleet's templates in one session. v0.1.1 adds the presets above, and:

- The flanger and the phaser move at the same speed whatever monitors show the
  layer, and the preview matches the output. Resolume draws each moment more than
  once, for its preview, its output and its thumbnails, and each of those draws
  used to step the LFOs, so they ran fast and no two views agreed.
- It gives Resolume back every drawing setting it found. Under a host that left
  blending or a scissor on, it used to draw the wrong picture: a scissor the size
  of the picture cut the planar stream, which is three planes tall, to its first
  plane.
- Creating the effect no longer runs a shell: it took 5.5 ms and now takes
  11–29 µs, and touches no disk (inside Resolume the first one also checks its
  presets, above). The log folder is made when the effect starts drawing, and a
  quote in your home folder's path no longer breaks it.

**macOS, v0.1.1 in Resolume Arena 7.29**: Resolume has only driven it through its
REST API. It loads, and every one of the six presets is listed under SW Databend
and recalls exactly the values `presets/arena.json` asks for, read back through
the API. Each was drawn there as a still on a test picture; none was watched
moving, so the fixes above are proven by the harness, not in Resolume.

What `tools/verify.sh` establishes on this Mac (Apple M4 Max, macOS 26.4), on a
fresh universal build, at **320×180 and 1280×720**:

| check | what it establishes |
| --- | --- |
| `--echo` | a delay of one line + 7 samples ghosts at (+1, +7); the same delay in samples (Lp + 7) lands there too, and with 5 samples of padding at (+1, +2), as the stride predicts; the whole picture matches the closed form with **worst 0** against a 9.7e-6 tolerance, four cases |
| `--feedback` | 14 echoes at (j, 7j) with amplitude m gʲ down to one code, worst 5.7e-8 of signal; the plugin's 14 taps are the count one float-file code predicts |
| `--interleave` | D = 4 puts R's echo in G one pixel on, G's in B, B's in the next pixel's R; D = 3 keeps every colour; D = L + 1 lands a line down in G; whole-picture **worst 0**, six cases |
| `--flanger` | on 179 of 180 and 720 of 720 lines the ghost's offset is the LFO's value at that line's stream time, 16.1 to 48.0 samples across the picture; worst 0.0014 of 0.0015 samples (the LFO's own slope over one sample) |
| `--allpass` | with 4 and 12 stages sweeping 0..0.9, a noise picture's energy is kept to 1e-5 of 226 and 4e-4 of 3596; every one of 172,800 / 2,764,800 samples matches the serial double cascade to 1.6e-7 / 7e-7 against a bound of 4e-5; the plugin's window (283, 660) is the stated one; at a quarter of that window the error is 580 tolerances |
| `--wrap` | 1.4375 of full scale exports as 111/255 (8-bit Wrap), 1 (8-bit Clip), 0.21875 (16-bit Wrap), 32767/32768 (16-bit Clip), 1 (float); 0.6289 quantises exactly; worst 3e-8 |
| `--pitch` | bars of period 16 come out with period 32 at Ratio 1/2 and 8 at Ratio 2 (autocorrelation ≥ 0.88 of R(0) at the period, ≤ −0.94 at the half period), 16 bypassed |
| `--repeats` | from v0.1.1: twelve instants of the moving card with every effect on, each drawn three times at one host time, give the bytes drawn once at every instant, in seconds and in Resolume's milliseconds; 24 of the 36 draws are repeats and the LFO counter ends at 12 (v0.1.0's ended at 36 and differed from instant 0); a clock that never moves still steps the LFOs once in nine draws, and with no clock at all every draw is a frame |
| `--glstate` | from v0.1.1: three hosts (FFGL's defaults; every binding something else, with additive blending, a picture-sized scissor, culling and the depth test on; and that with a pixel pack and unpack buffer bound), phaser on and off: every item handed back, no GL error, the picture the default host's. v0.1.0 left the program, the vertex array, units 0–3, the active unit and the clear colour changed (39 items under the dirty host), and the scissor cut the planar stream to its first plane |
| `--construct` | from v0.1.1: the first constructor takes 11–29 µs (bound 1 ms; v0.1.0's shell took 5.5 ms) and makes no log folder; InitGL makes it and writes the log |
| repeats (`--pipe`) | from v0.1.1: a moving clip piped once and piped three times an instant, in seconds and in milliseconds, at the defaults and with every effect on, the same bytes; so is the 40-frame `--out` card. v0.1.0: 24 of 24 frames differed |
| `--negative` | eight perturbed plugins — the stride ignoring padding, a flat echo gain, an interleaved stream laid out planar, a frozen LFO, the window cut to a quarter, an integer format that never wraps, a pitch shifter reading at 1/r, every draw counted as a new frame — each **fails** its check |
| Arena presets | from v0.1.1: the preset XML compiled in is what `presets/arena.json` says (the preset kit's `build . --check`) |
| mutation | one character of the shipped echo shader (`n - k * Delay` → `n + k * Delay`) failed 17 of 25 checks at both rasters, then reverted |
| `--laws`, `--names`, `--window` | every control law at 21 points; the dyadic promises; 30 names unique and within 16 characters, the host reads `SW Databend` / `DB01` / effect; the phaser's window is 207 at the defaults and at most 682 over the whole control range (limit 1024) |
| `tools/sweep.py` | all **25** controls measurably change the picture |
| shaders | all 8, as the plugin compiles them, through `glslc` |
| `--pipe` | 2.5 frames in, exactly 2 out; an unknown cue refused (2); a failed render and a closed stdout (`\| head -c 1`) each exit 1 |
| the bundle | universal (`x86_64 arm64`), exports `plugMain`, ad-hoc signs; `oxbow` reports `SW Databend` / `DB01` / `effect` and renders 120 frames through `plugMain` |

Render cost at the defaults, best of three runs of 60 frames after a warm-up,
`glFinish` both sides, on a GPU shared with other builds: **2.9 ms** at 720p,
**5.8 ms** at 1080p, **18.7 ms** at 4K; with the pitch shifter on as well, 2.9 /
5.0 / 21.9. The phaser's restart window is where the time goes (207 samples
re-run once per 16-sample chunk at the defaults, from a bound that's rigorous
and about twice as long as the error needs), so 4K isn't real time with the
phaser on. macOS figures only.

I chose the defaults by watching twelve of Resolume's bundled demo clips through
the harness's `--pipe`. With Wrap, every phaser overshoot past full scale
wrapped and eight of twelve clips flooded; with Interleaved every clip went
pink, because every effect rotates the hue of an interleaved stream. Both are
the mechanism doing its job, and both are one click away if that's the look you
want, but the defaults are Planar and Clip.

### Not established

**In Resolume on macOS it's only been driven through Arena's REST API** (above):
it loads, and its presets list, recall and draw as stills. Everything in the table
was compiled, rendered and measured offline against the real plugin class in a
headless CGL context, plus an `oxbow` load. Nobody has watched it moving in Arena's
own window, so the comb and the sweep under Resolume's repeated draws are the
harness's measurement, not something seen in Resolume.

On Windows, in Resolume Arena 7.27.1 (win-lab, Mesa llvmpipe, no GPU,
2026-09-24), v0.1.0's DLL loads from Extra Effects, registers as
`SW Databend` / `DB01` / effect, all 31 host controls match the declaration, it
renders and Arena's log stays clean. That's 9 of the fleet gate's 9 checks, with
21 of the 26 controls it measures (the plugin's 25 and Arena's own Opacity)
moving the picture (ten under a precondition) and five
inconclusive on the gate's single frames (Rate, Depth, Flanger On, Phaser Rate and
Line Padding: the LFOs' phase advances every frame, so the gate's noise floor
covers them; the harness measures each against its closed form). Software
rendering says nothing about a GPU or about speed.
v0.1.1 on Windows: Arena 7.27.1 on win-lab (Mesa llvmpipe) loaded it with every control as declared and listed and recalled all 6 presets exactly; the gate passed 9 checks and failed none.

Footage has been seen through the harness's `--pipe` (twelve demo clips at
two rasters, and the release video). **No phaser feedback**: a swept-coefficient
loop has no bound of the kind the window rests on, and the exact alternative
is a serial pass over millions of samples (`AGENTS.md`). No OpenFX port, and no
Preset control: the six presets are only in Resolume's own menu. There's a
[user guide](https://stoatworks-labs.com/software/databend/guide/), and the
browser demo below.

## Browser demo

[databend-demo.stoatworks-labs.com](https://databend-demo.stoatworks-labs.com/) runs
the plugin's own seven passes in WebGL2 on generated clips, with every control the
plugin declares. The ten shader bodies are copied unedited and
`demo/tools/check_shaders.py` (run by `tools/verify.sh`) fails if a character drifts.
The CPU half (the control laws in `Controls.cpp`, the echo's tap count and the
phaser's window bound in `Model.h`, the per-frame arithmetic in `Databend.cpp`) is
a hand port to JavaScript, and the only check on a port is someone reading it,
though it does reproduce `dbtest --window`'s whole table and the 207-sample
default. The four integer controls are dropdowns there, because the kit has no
integer type. On the same 960×540 colour-bars frame the page and `dbtest --pipe`
agree on every pixel exactly with the echo, the export and the layouts (Planar,
Interleaved + Wrap, 16-bit signed + Columns + 5 samples of padding) and within
1/255 with the pitch shifter on. That was measured once, on 2026-09-24,
SwiftShader against Metal GL, with the flanger and phaser off because their LFO
phase rides on a frame counter the two don't share. The page draws each instant
once, so v0.1.1's repeat guard has nothing to do there and isn't ported, and the
Arena presets are Resolume's menu, not a control, so they aren't on it. The page
says on its face what it isn't. `demo/vendor/` is the shared kit from
`stoatworks-backend/resolume-demo`; a push to main redeploys the Worker.

## Build

Needs CMake 3.15+, a C++17 compiler, and the FFGL SDK submodule.

```bash
git clone --recursive https://github.com/stoatworks-labs/databend
cd databend
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
cmake --install build     # into ~/Documents/Resolume Arena/Extra Effects
```

macOS builds are universal (Apple Silicon + Intel) by default; add
`-DCMAKE_OSX_ARCHITECTURES=arm64` for a quicker dev build. Windows needs GLEW via vcpkg.

## Building and testing

The offline harness renders the real plugin class headlessly:

```bash
./build/dbtest --out /tmp/frame.png --size 1920x1080   # the moving card
./build/dbtest --list                                  # every control, kind and default
./build/dbtest --echo --feedback --interleave           # the echo, measured
./build/dbtest --flanger --allpass --wrap --pitch       # the rest, measured
./build/dbtest --repeats --glstate                     # three draws an instant; the host's GL state
./build/dbtest --construct                             # the first constructor: microseconds, no disk
./build/dbtest --negative                              # and the checks can fail
./build/dbtest --offline                               # what needs no GL (CI)
./build/dbtest --bench                                 # 720p, 1080p and 4K
python3 tools/sweep.py                                 # no control is silently dead
python3 demo/tools/check_shaders.py                    # the browser demo's shaders are the plugin's
tools/verify.sh                                        # all of it, on a fresh universal build
```

Every check takes `--size`; run it at 320×180 as well as the raster you care about.
Footage goes through the real shaders with `--pipe`, in the fleet's frame format:

```bash
ffmpeg -i in.mov -f rawvideo -pix_fmt rgba - \
  | ./build/dbtest --pipe --size 1920x1080 --script cues.txt \
  | ffmpeg -f rawvideo -pix_fmt rgba -s 1920x1080 -r 50 -i - out.mov
```

`--repeat 3 --host-clock ms` draws every frame three times at one host time in
Resolume's milliseconds, as Arena does; the output is the same bytes as without it.

The presets in Resolume's menu are written by hand in `presets/arena.json`.
`arena_presets.py build .`, from the fleet's preset kit
(stoatworks-backend/resolume-presets), turns that into the XML under
`presets/arena/`, which is committed and compiled into the plugin, and
`tools/verify.sh` checks it is current.

See [`CLAUDE.md`](CLAUDE.md) for the full command reference and
[`AGENTS.md`](AGENTS.md) for the model and the traps.

<!-- attributions:start -->
This project is built on other people's work — see [ATTRIBUTIONS.md](ATTRIBUTIONS.md).
<!-- attributions:end -->

## Licence

MIT — see [LICENSE](LICENSE).
