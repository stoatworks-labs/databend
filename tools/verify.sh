#!/usr/bin/env bash
#
# Everything that can be checked without a host, in one go, in the order that
# fails fastest.
#
#   tools/verify.sh
#
# Each check answers a question none of the others can:
#
#   build         a FRESH universal Release build. Not the dev build: CMake
#                 latches the architecture list at the first target, so the
#                 only build worth measuring is one configured from nothing.
#   shaders       does every shader compile, through a real GLSL compiler
#                 (tools/check-shaders.sh, which CI runs too), on the exact
#                 strings `dbtest --dump-shaders` writes.
#   demo          the browser demo's copy of every shader is still the
#                 plugin's, character for character (demo/tools/check_shaders.py).
#   offline       the checks that need no GL:
#                   --laws       every control law against its statement, the
#                                dyadic promises and the echo's tap count
#                   --names      nothing a host will silently truncate; the
#                                host reads SW Databend / DB01 / effect
#                   --window     the phaser's restart window over the control
#                                range is under its limit
#   physics       every rendering check, at TWO rasters: 320x180, which is
#                 what CI renders at, and 1280x720. Each is measured out of
#                 the picture:
#                   --echo       a delay of a line + k samples ghosts one line
#                                down and k across; padding moves it as the
#                                stride predicts
#                   --feedback   the nth echo at n ( k, 1 ) with amplitude m g^n
#                   --interleave a delay = 1 (mod 3) puts R's echo in G, G's
#                                in B, B's in the next pixel's R
#                   --flanger    the ghost's offset on every line is the LFO's
#                                value at that stream time
#                   --allpass    the phaser keeps a noise line's energy; the
#                                windowed GPU form matches the serial cascade
#                   --wrap       8-bit wraps past full scale, 16-bit wraps,
#                                float clips
#                   --pitch      a bar pattern's period is stretched by 1 / r
#                   --repeats    a host drawing each instant three times
#                                gets the film drawn once, in seconds or
#                                Resolume's milliseconds; a stopped clock
#                   --glstate    the host's GL state survives every draw,
#                                and a dirty host gets the same picture
#                   --negative   every one of those FAILS on a perturbed effect
#   construct     the first constructor takes microseconds and touches no
#                 disk (its own process: it must be the first constructor).
#   repeats       Resolume draws each instant two or more times (preview,
#                 output, thumbnails): a moving clip piped once, three times
#                 an instant, and three times in milliseconds, the same
#                 bytes; and the --out card the same way.
#   pipe          the fleet's --pipe contract: whole frames only, a cue naming
#                 no control refused, and exit 1 -- not a silent 0, not a
#                 SIGPIPE 141 -- on a failed render or a closed stdout, the
#                 last proved with `| head -c 1`.
#   sweep         does every control change the picture.
#   bench         the render cost, for the record. Not pass/fail.
#   registration  does the bundle contain a plugin at all -- a file-scope
#                 CFFGLPluginInfo nothing names, which a linker may drop while
#                 still producing a bundle that loads and exports plugMain.
#   lipo          is the build really universal.
#   plist         does CFBundleExecutable name the binary that is on disk.
#   codesign      the exact command the release job runs, against a copy.
#   oxbow         a real FFGL host loads the bundle and reports the name, id
#                 and type it sees -- the name field is not null-terminated
#                 and a host truncates silently past 16 characters.
#
set -uo pipefail

cd "$(dirname "$0")/.."

# oxbow, the FFGL test host. It sits beside this repo's checkout -- and from
# a git worktree `..` is the worktrees folder, not Projects/resolume, so the
# main checkout is found through git's common dir as well. OXBOW names the
# binary outright.
OXBOW_REPO=""
for candidate in "../oxbow" \
                 "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")/../oxbow"; do
	if [ -d "$candidate/build" ]; then
		OXBOW_REPO="$candidate"
		break
	fi
done
OXBOW_REPO="${OXBOW_REPO:-../oxbow}"

BUILD="${BUILD:-build-universal}"
failures=0

step() { printf '\n\033[1m== %s\033[0m\n' "$1"; }
pass() { printf '   \033[32mok\033[0m   %s\n' "$1"; }
fail() { printf '   \033[31mFAIL\033[0m %s\n' "$1"; failures=$(( failures + 1 )); }

step "build (fresh universal Release, $BUILD)"
rm -rf "$BUILD"
if cmake -B "$BUILD" -DCMAKE_BUILD_TYPE=Release >/dev/null 2>&1 \
   && cmake --build "$BUILD" --parallel 4 >/dev/null 2>&1; then
	pass "builds"
else
	fail "build failed -- run: cmake -B $BUILD -DCMAKE_BUILD_TYPE=Release && cmake --build $BUILD"
	exit 1
fi

DBTEST="$BUILD/dbtest"

step "shaders"
if out=$(tools/check-shaders.sh "$DBTEST" 2>&1); then
	pass "$( printf '%s\n' "$out" | tail -1 | sed 's/^ *//' )"
else
	fail "a shader does not compile"
	printf '%s\n' "$out"
fi

#---------------------------------------------------------------------------
# The browser demo's copy of every shader is the plugin's, character for
# character. A drifted comment counts. It says nothing about the page's PORT
# of the CPU half; only a reader checks that.
#---------------------------------------------------------------------------
step "demo shaders"
if [ -f demo/tools/check_shaders.py ]; then
	if out=$(python3 demo/tools/check_shaders.py 2>&1); then
		pass "$( printf '%s\n' "$out" | tail -1 )"
	else
		fail "the demo's shaders have drifted from source/Shaders.cpp"
		printf '%s\n' "$out" | tail -12
	fi
else
	printf '   skipped: no demo/\n'
fi

step "offline (no GL)"
for check in laws names window; do
	if out=$("$DBTEST" --$check 2>&1); then
		summary=$( printf '%s\n' "$out" | grep -v '^$' | grep -v 'checks,' | grep -v '^   ' | tail -1 )
		pass "dbtest --$check: $summary"
	else
		fail "dbtest --$check"
		printf '%s\n' "$out" | sed 's/^/      /'
	fi
done

for size in 320x180 1280x720; do
	step "physics at $size"
	for check in echo feedback interleave flanger allpass wrap pitch repeats glstate negative; do
		if out=$("$DBTEST" --$check --size $size 2>&1); then
			pass "dbtest --$check: $( printf '%s\n' "$out" | grep -v '^$' | grep -v 'checks,' | tail -1 )"
		else
			fail "dbtest --$check at $size"
			printf '%s\n' "$out" | sed 's/^/      /'
		fi
	done
done

step "construct"
if out=$("$DBTEST" --construct --size 320x180 2>&1); then
	pass "$( printf '%s\n' "$out" | grep '^construct' | sed 's/  ok$//' )"
else
	fail "dbtest --construct"
	printf '%s\n' "$out" | sed 's/^/      /'
fi

#---------------------------------------------------------------------------
# Resolume draws each instant two or more times -- the preview, the output,
# thumbnails -- SetTime repeating the same time, in milliseconds. The LFOs'
# phase is a frame counter; before the guard each extra draw stepped it, so
# the comb and the sweep ran fast and no two monitors agreed. A moving clip
# piped once, three times an instant (--repeat 3), and three times in
# Resolume's milliseconds, must be the same bytes; so must the --out card.
#---------------------------------------------------------------------------
step "repeats"
clip=$( mktemp ); once=$( mktemp ); again=$( mktemp )
python3 - "$clip" <<'PY'
import sys
w, h, n = 160, 90, 24
out = bytearray()
for f in range(n):
    for y in range(h):
        for x in range(w):
            on = ((x + 3 * f) // 8 + y // 6) % 2
            out += bytes((200 if on else 30, x * 255 // w, y * 255 // h, 255))
open(sys.argv[1], "wb").write(out)
PY
repeat_ok=1
for effects in "" "Pitch On=1"; do
	set -- ; [ -n "$effects" ] && set -- --set "$effects"
	"$DBTEST" --pipe --size 160x90 "$@" < "$clip" > "$once" 2>/dev/null || { fail "the clip piped once${effects:+ ($effects)}"; repeat_ok=0; }
	for clock in s ms; do
		"$DBTEST" --pipe --size 160x90 "$@" --repeat 3 --host-clock $clock < "$clip" > "$again" 2>/dev/null || { fail "the clip piped three times an instant ($clock)"; repeat_ok=0; }
		if [ ! -s "$once" ] || ! cmp -s "$once" "$again"; then
			fail "the clip drawn three times an instant ($clock${effects:+, $effects}) is not the clip drawn once"
			repeat_ok=0
		fi
	done
done
set --
"$DBTEST" --out "$once.png" --size 320x180 >/dev/null 2>&1 && "$DBTEST" --out "$again.png" --size 320x180 --repeat 3 --host-clock ms >/dev/null 2>&1
if [ $? -ne 0 ] || ! cmp -s "$once.png" "$again.png"; then
	fail "the --out card drawn three times an instant (ms) is not the card drawn once"
	repeat_ok=0
fi
rm -f "$clip" "$once" "$again" "$once.png" "$again.png"
[ "$repeat_ok" -eq 1 ] && pass "drawn once or three times an instant, in seconds or milliseconds, the same bytes: a moving clip piped at the defaults and with every effect on, and the 40-frame card"

#---------------------------------------------------------------------------
# --pipe, in the fleet's frame format.
#---------------------------------------------------------------------------
step "pipe"
frame=$(( 64 * 36 * 4 ))
raw=$( mktemp ); many=$( mktemp ); cues=$( mktemp )
head -c $(( frame * 5 / 2 )) /dev/zero > "$raw"
head -c $(( frame * 40 )) /dev/zero > "$many"

got=$( "$DBTEST" --pipe --size 64x36 < "$raw" 2>/dev/null | wc -c | tr -d ' ' )
status=${PIPESTATUS[0]}
if [ "$status" -eq 0 ] && [ "$got" = "$(( frame * 2 ))" ]; then
	pass "2.5 frames in, exactly 2 frames out, clean exit"
else
	fail "2.5 frames in gave $got bytes out (want $(( frame * 2 ))), exit $status"
fi

# Read from a file, not a pipe: a writer killed by SIGPIPE would fail the
# pipeline whatever dbtest did, and the refusal would pass for the wrong reason.
printf '0 No Such Control 0.5\n' > "$cues"
"$DBTEST" --pipe --size 64x36 --script "$cues" < "$raw" >/dev/null 2>&1
status=$?
if [ "$status" -eq 2 ]; then
	pass "a cue naming no parameter is refused (exit 2)"
else
	fail "a cue naming no parameter gave exit $status, not 2"
fi

# A failed render stops the stream with exit 1 and nothing after it. The
# failure is injected by the harness (--fail-render-at), because the plugin
# only fails on input no ffmpeg would send.
got=$( "$DBTEST" --pipe --size 64x36 --fail-render-at 1 < "$raw" 2>/dev/null | wc -c | tr -d ' ' )
status=${PIPESTATUS[0]}
if [ "$status" -eq 1 ] && [ "$got" = "$frame" ]; then
	pass "a failed render at frame 1: exit 1, one frame out"
else
	fail "a failed render at frame 1 gave exit $status and $got bytes (want 1 and $frame)"
fi

# A reader that takes one byte and goes away: forty frames is far more than a
# pipe buffer holds, so a write after head leaves must fail. Exit 1, said on
# stderr -- not the 141 of a process SIGPIPE killed before it could say anything.
"$DBTEST" --pipe --size 64x36 < "$many" 2>/dev/null | head -c 1 >/dev/null
status=${PIPESTATUS[0]}
if [ "$status" -eq 1 ]; then
	pass "a closed stdout (| head -c 1): exit 1"
else
	fail "a closed stdout gave exit $status, not 1"
fi
rm -f "$raw" "$many" "$cues"

step "sweep"
if out=$(python3 tools/sweep.py --binary "$DBTEST" 2>/dev/null); then
	pass "$( printf '%s\n' "$out" | tail -1 )"
else
	fail "tools/sweep.py reports a dead control"
	printf '%s\n' "$out" | grep -E '^DEAD|DEAD CONTROLS' | sed 's/^/      /'
fi

step "bench (for the record)"
"$DBTEST" --bench --frames 60 2>&1 | sed -n '3,6p' | sed 's/^/   /'

BUNDLE="$BUILD/Databend.bundle"
BIN="$BUNDLE/Contents/MacOS/Databend"

if [ "$(uname)" = "Darwin" ] && [ -d "$BUNDLE" ]; then
	step "registration"
	# `nm ... | grep -q X` FAILS when grep FINDS its match under `set -o pipefail`:
	# grep exits at once, nm takes SIGPIPE, and the pipeline reports failure.
	# Capture and match instead of piping.
	syms=$(nm -gU "$BIN" 2>/dev/null)
	case "$syms" in
		*_plugMain*) pass "exports plugMain" ;;
		*) fail "no plugMain -- the bundle contains no plugin" ;;
	esac

	step "lipo"
	archs=$(lipo -archs "$BIN" 2>/dev/null)
	case "$archs" in *arm64*) pass "arm64 present" ;; *) fail "no arm64 (got: $archs)" ;; esac
	case "$archs" in *x86_64*) pass "x86_64 present" ;; *) fail "no x86_64 (got: $archs) -- a universal build was asked for" ;; esac

	step "plist"
	exe=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$BUNDLE/Contents/Info.plist" 2>/dev/null)
	ident=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUNDLE/Contents/Info.plist" 2>/dev/null)
	if [ -n "$exe" ] && [ -f "$BUNDLE/Contents/MacOS/$exe" ]; then
		pass "CFBundleExecutable ($exe) is on disk"
	else
		fail "CFBundleExecutable is '$exe' but no such binary exists -- codesign will fail after the tag"
	fi
	if [ "$ident" = "com.stoatworks.ffgl.databend" ]; then
		pass "CFBundleIdentifier is $ident"
	else
		fail "CFBundleIdentifier is '$ident'"
	fi

	step "codesign"
	tmp=$(mktemp -d)
	cp -R "$BUNDLE" "$tmp/" 2>/dev/null
	if codesign --force --sign - --timestamp=none "$tmp/Databend.bundle" >/dev/null 2>&1; then
		pass "ad-hoc signs (the command the release job runs)"
	else
		fail "ad-hoc signing failed"
	fi
	rm -rf "$tmp"

	step "oxbow"
	OXBOW="${OXBOW:-$OXBOW_REPO/build/oxbow}"
	if [ -x "$OXBOW" ]; then
		probe=$("$OXBOW" probe "$BUNDLE" 2>&1)
		for want in "name:        SW Databend" "id:          DB01" "type:        effect"; do
			case "$probe" in
				*"$want"*) pass "host sees '$want'" ;;
				*) fail "host does not see '$want' -- see: $OXBOW probe $BUNDLE" ;;
			esac
		done
		self=$("$OXBOW" selftest "$BUNDLE" 2>&1)
		case "$self" in
			*"selftest:    PASS"*) pass "instantiates through plugMain and renders 120 frames" ;;
			*) fail "oxbow selftest did not pass -- see: $OXBOW selftest $BUNDLE" ;;
		esac
	else
		printf '   skipped: oxbow not built at %s\n' "$OXBOW"
	fi
fi

# ---------------------------------------------------------------------------
# Arena presets: the XML compiled into the plugin (presets/arena/**.xml) must be
# what presets/arena.json says, built by the fleet kit in
# stoatworks-backend/resolume-presets. The kit lives outside this repo, so a
# machine without the backend checkout skips the check.
# ---------------------------------------------------------------------------
step "Arena presets"
KIT="${ARENA_PRESETS_KIT:-$HOME/Projects/infrastructure/stoatworks-backend/resolume-presets/arena_presets.py}"
if [[ ! -f "$KIT" ]]; then
	printf '   skipped: no kit at %s -- presets/arena/**.xml is UNCHECKED\n' "$KIT"
elif python3 "$KIT" build . --check >/dev/null 2>&1; then
	pass "presets/arena/**.xml agrees with presets/arena.json"
else
	fail "presets/arena/**.xml is stale: run $KIT build ."
fi

printf '\n'
if [ "$failures" -eq 0 ]; then
	printf '\033[32mall checks passed\033[0m\n'
else
	printf '\033[31m%d check(s) failed\033[0m\n' "$failures"
fi
exit $(( failures > 0 ? 1 : 0 ))
