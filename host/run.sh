#!/usr/bin/env bash
# Runs one of the games on this PC: its host build (make host), the same
# game and port code as the board's, with the span engine emulated
# (core/firmware/span_emu.c) and the board's memory layout and heap, on the
# files of the SD card that sdcard/make_sdcard.sh builds (make sdcard).
#
# Usage: host/run.sh GAME [ARGS...]
#   quake       Quake 640 x 360. ARGS: Quake's command line (default: the
#               demo loop), e.g. +map e1m1 or +timedemo demo1
#   descent     Descent 640 x 360; descent320 at 320 x 240. ARGS: [SCRIPT],
#               a file of timed keys and screenshots (descent/tools/host/host.c;
#               descent/tools/host/level1.txt starts level 1). Without one it
#               plays in a window (keyboard; F11 the span engine off/on, F12
#               a picture); M20_WINDOW=1 also shows a script's run
#   trx         Tomb Raider (TRX) 640 x 360. ARGS: none (the environment below)
#   sshock      System Shock 640 x 480. ARGS: [SCRIPT], timed keys, clicks and
#               screenshots (sshock/README.md; default sshock/tools/host/newgame.txt,
#               a new game and a few moves; audiolog.txt plays an audio log).
#               With M20_WINDOW=1 it plays in a window (keyboard and mouse,
#               F mouselook), no script unless one is given. Its saves start
#               afresh each run (the scripts' timings assume the intro),
#               unless M20_KEEP=1 (the default in a window)
#
# Environment:
#   M20_CARD=dir     the card's file tree (default sdcard/out/card)
#   M20_HOSTOUT=dir  where each game's writable files go: DIR/GAME/ (default host/out)
#   M20_FRESH=1      start the game's writable copy afresh (its saves and settings go)
# and each game's own variables, passed through: M20_STEPS=N (stop after frame
# N, headless), M20_SHOTS=a,b,.. (screenshots of those frames, as fNNNNN.ppm in
# DIR/GAME/), M20_WINDOW=1 (a window: Quake, Shock; TRX opens one unless
# M20_STEPS, Descent unless a script),
# and the rest in each game's README (host harness).
#
# Nothing is written into the card's tree. Quake writes next to its data
# (config.cfg, saves), so it runs on a copy of QUAKE/ in DIR/quake/root, the
# large files linked to the card's and the small ones copied (a rewritten
# file can't reach the card's); Descent, TRX and System Shock read the card
# and write into DIR/GAME/ themselves.
# At the exit each prints the emulator's counters (span_emu at the exit:
# zero_spans, z_layout, z_stale: spans or depth buffers the board would
# draw differently; 0 is right).
set -euo pipefail

TOP=$(realpath "$(dirname "$0")/..")
CARD=$(realpath -m "${M20_CARD:-$TOP/sdcard/out/card}")
HOSTOUT=$(realpath -m "${M20_HOSTOUT:-$TOP/host/out}")

usage() { sed -n '2,/^set /p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }
[ $# -ge 1 ] || usage 1
GAME=$1; shift
case $GAME in -h|--help) usage ;; esac

need() {   # a file from the card or a build, with the way to get it
    [ -e "$1" ] || { echo "run.sh: missing $1 ($2)" >&2; exit 1; }
}

# DIR/GAME/root/SUBDIR: the card's SUBDIR, directories made, files over
# 1 MB linked, smaller ones copied (kept from earlier runs unless M20_FRESH)
writable_root() {
    local sub=$1 root=$OUT/root
    need "$CARD/$sub" "make sdcard, or M20_CARD=..."
    [ "${M20_FRESH:-0}" = 1 ] && rm -rf "$root"
    mkdir -p "$root"
    (cd "$CARD" && find "$sub" -type d) | while read -r d; do mkdir -p "$root/$d"; done
    (cd "$CARD" && find "$sub" -type f) | while read -r f; do
        [ -e "$root/$f" ] || [ -L "$root/$f" ] && continue
        if [ "$(stat -c %s "$CARD/$f")" -gt 1048576 ]; then
            ln -s "$CARD/$f" "$root/$f"
        else
            cp -p "$CARD/$f" "$root/$f"
        fi
    done
}

OUT=$HOSTOUT/$GAME
mkdir -p "$OUT"
case $GAME in
quake)
    BIN=$TOP/quake/build-host/quake
    need "$BIN" "make host"
    writable_root QUAKE
    cd "$OUT"
    M20_DATA=$OUT/root M20_OUT=$OUT exec "$BIN" "$@"
    ;;
descent|descent320)
    if [ "$GAME" = descent ]; then BIN=$TOP/descent/build-host-640x360/descent-host
    else BIN=$TOP/descent/build-host/descent-host; fi
    need "$BIN" "make host"
    need "$CARD/DESCENT/descent.hog" "make sdcard, or M20_CARD=..."
    # (the harness links OUTDIR/DESCENT to the data, read only, and writes
    # the pilots, descent.cfg and the screenshots into OUTDIR)
    script=()
    [ $# -ge 1 ] && script=("$(realpath "$1")")
    cd "$OUT"
    exec "$BIN" "$CARD/DESCENT" "$OUT" "${script[@]}"
    ;;
trx)
    BIN=$TOP/trx/build-host-640x360-t-e/tomb1
    need "$BIN" "make host"
    need "$CARD/TOMB1/DATA" "make sdcard, or M20_CARD=..."
    # (reads from M20_OUT first, then the card; writes only to M20_OUT)
    cd "$OUT"
    M20_DATA=$CARD M20_OUT=$OUT exec "$BIN" "$@"
    ;;
sshock)
    BIN=$TOP/sshock/build-host/sshock-host
    need "$BIN" "make host"
    need "$CARD/SSHOCK" "make sdcard, or M20_CARD=..."
    # (the game's own files, prefs.txt, saves, go to OUTDIR/SSHOCK; the
    # screenshots and audio.wav to OUTDIR)
    script=()
    if [ $# -ge 1 ]; then script=("$(realpath "$1")")
    elif [ "${M20_WINDOW:-0}" != 1 ]; then script=("$TOP/sshock/tools/host/newgame.txt"); fi
    keep=${M20_KEEP:-$([ "${M20_WINDOW:-0}" = 1 ] && echo 1 || echo 0)}
    [ "$keep" = 1 ] || rm -rf "$OUT/SSHOCK"
    cd "$OUT"
    M20_WINDOW=${M20_WINDOW:-0} exec "$BIN" "$CARD" "$OUT" "${script[@]}"
    ;;
*)
    echo "run.sh: unknown game $GAME (quake, descent, descent320, trx, sshock)" >&2
    exit 1
    ;;
esac
