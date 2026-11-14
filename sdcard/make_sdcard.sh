#!/usr/bin/env bash
# Builds the SD card for the m20: the game ports, their data and their
# pre-rendered music, as a file tree (OUT/card/) and as a disk image
# (OUT/m20-sd.img: one exFAT partition with 128 KB clusters, as
# core/tools/sdimg explains) to write to a card. The boot screen lists the
# .BIN files in the card's root; each game reads its data from its own
# directory.
#
# Usage: make_sdcard.sh [options]
#   --pak SOURCE    Quake's shareware PAK0.PAK, or quake106.zip, which holds it;
#                   its files are realigned to 64 bytes (quake/tools/alignpak.py)
#                   (default: quake/data/download/res/ID1/PAK0.PAK, then
#                   quake/data/download/quake106.zip; see quake/data/README.md)
#   --args LINE     Quake's command line, as QUAKE/m20args.txt (default: none,
#                   the built-in one: the demo loop); e.g. --args "+timedemo demo1"
#   --descent DIR   Descent shareware 1.4 (descent.hog, descent.pig); default:
#                   descent/data, downloaded there if missing
#   --shock DIR     System Shock's CD version: the SSHOCK directory (holds DATA/);
#                   default: sshock/data/SSHOCK
#   --openlara DIR  OpenLara's packed Tomb Raider data (.PKD, TITLE.SCR,
#                   TRACKS.AD4); default: openlara/data/OPENLARA
#   --no-download   download nothing: Descent is left out if it isn't there
#   --no-music      leave out the music (rendering it takes a while)
#   --no-logs       System Shock without its audio logs and barks (61 MB less)
#   --no-image      only the file tree, no image
#   --size MB       the image's size (default: the files plus some room, in 64 MB steps)
#   --out DIR       where everything goes (default: sdcard/out)
# A game whose data isn't there is left out. Music renders are kept in
# OUT/music and reused; delete OUT/music/GAME to render again. Files keep
# their sources' times, so that core/tools/sdput/sdput.py sync OUT/card (or
# make sync) sends only what changed to the card in the board.
set -euo pipefail

usage() { sed -n '2,31p' "$0" | sed 's/^# \{0,1\}//'; }
HERE=$(dirname "$(realpath "$0")")
TOP=$(realpath "$HERE/..")
OUT=$HERE/out
PAK="" ARGS="" DESCENT="" SHOCK="" OPENLARA=""
DOWNLOAD=1 MUSIC=1 IMAGE=1 SIZE="" SHOCK_OPTS=()
while [ $# -gt 0 ]; do
    case $1 in
    --pak) PAK=$(realpath "$2"); shift ;;
    --args) ARGS=$2; shift ;;
    --descent) DESCENT=$(realpath "$2"); shift ;;
    --shock) SHOCK=$(realpath "$2"); shift ;;
    --openlara) OPENLARA=$(realpath "$2"); shift ;;
    --no-download) DOWNLOAD=0 ;;
    --no-music) MUSIC=0 ;;
    --no-logs) SHOCK_OPTS+=(--no-logs) ;;
    --no-image) IMAGE=0 ;;
    --size) SIZE=$2; shift ;;
    --out) OUT=$(realpath -m "$2"); shift ;;
    -h | --help) usage; exit 0 ;;
    *) echo "unknown option $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done
# first PATH...: the first of the paths that exists, or nothing
first() {
    local p
    for p; do [ -e "$p" ] && { realpath "$p"; return; }; done
    return 0
}
[ -n "$PAK" ] || PAK=$(first "$TOP/quake/data/download/res/ID1/PAK0.PAK" "$TOP/quake/data/download/quake106.zip")
[ -z "$PAK" ] || [ -f "$PAK" ] || { echo "$PAK: no such file" >&2; exit 1; }
[ -n "$SHOCK" ] || SHOCK=$(first "$TOP/sshock/data/SSHOCK")
[ -n "$OPENLARA" ] || OPENLARA=$(first "$TOP/openlara/data/OPENLARA")
[ -n "$DESCENT" ] || DESCENT=$(first "$TOP/descent/data/descent.pig")
[ -z "$DESCENT" ] || [ -d "$DESCENT" ] || DESCENT=$(dirname "$DESCENT")

# The tools, before anything is built
missing=()
need() { command -v "$1" > /dev/null || missing+=("$2"); }
need make make
need python3 python3
need riscv64-unknown-elf-gcc gcc-riscv64-unknown-elf
need riscv64-unknown-elf-g++ g++-riscv64-unknown-elf
if command -v riscv64-unknown-elf-gcc > /dev/null &&
    ! riscv64-unknown-elf-gcc -specs=picolibc.specs -E -x c /dev/null > /dev/null 2>&1; then
    missing+=(picolibc-riscv64-unknown-elf)
fi
case $PAK in *.zip | *.ZIP) need unzip unzip; need 7z 7zip ;; esac
if [ -z "$DESCENT" ] && [ $DOWNLOAD = 1 ]; then
    need curl curl; need unzip unzip; need 7z 7zip
fi
if [ $MUSIC = 1 ]; then
    need cmake cmake
    need ffmpeg ffmpeg
    need g++ g++
fi
[ $IMAGE = 1 ] && need cc gcc
if [ ${#missing[@]} -gt 0 ]; then
    echo "missing tools; on Debian or Ubuntu: sudo apt install ${missing[*]}" >&2
    exit 1
fi

CARD=$OUT/card
MUS=$OUT/music
GAMES=()
say() { printf '\n== %s ==\n' "$*"; }
# check FILE SIZE MD5: warn when the data isn't the version the ports were tested with
check() {
    local f=$1 size=$2 md5=$3
    [ -f "$f" ] || { echo "missing: $f" >&2; exit 1; }
    if [ "$(stat -c %s "$f")" != "$size" ] || [ "$(md5sum < "$f" | cut -d' ' -f1)" != "$md5" ]; then
        echo "warning: $f isn't the version the port was tested with; carrying on" >&2
    fi
}
# program DIR BIN NAME: builds DIR's BIN.bin and puts it in the root as NAME.BIN
program() {
    make -C "$TOP/$1" -j"$(nproc)" -s
    cp -p "$TOP/$1/build/$2.bin" "$CARD/$3.BIN"
}
# music GAME COMMAND...: runs GAME's make_music.sh into MUS/GAME (once), then
# links the files it put in MUS/GAME/card into the card
music() {
    local g=$1
    shift
    [ $MUSIC = 1 ] || return 0
    if [ ! -e "$MUS/$g/done" ]; then
        rm -rf "${MUS:?}/$g"
        "$@" "$MUS/$g" --to "$MUS/$g/card"
        touch "$MUS/$g/done"
    fi
    cp -al "$MUS/$g/card/." "$CARD/"
}
for p in core quake descent sshock openlara; do
    [ -f "$TOP/$p/Makefile" ] || [ -f "$TOP/$p/firmware/Makefile" ] ||
        { echo "$p/ is empty: git submodule update --init" >&2; exit 1; }
done

rm -rf "$CARD"
mkdir -p "$CARD"

if [ -n "$PAK" ]; then
    say "Quake"
    make -C "$TOP/quake" -j"$(nproc)" -s
    cp -p "$TOP/quake/build-pgo/quake.bin" "$CARD/QUAKE.BIN"
    mkdir -p "$CARD/QUAKE/id1"
    case $PAK in
    *.zip | *.ZIP)   # quake106.zip: resource.1 is an LHA archive that 7z unpacks
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        unzip -q -d "$tmp" "$PAK" resource.1
        (cd "$tmp" && 7z x -y resource.1 > /dev/null)
        src=$(find "$tmp" -ipath '*/id1/pak0.pak' | head -1)
        [ -n "$src" ] || { echo "$PAK: no ID1/PAK0.PAK in its resource.1" >&2; exit 1; }
        ;;
    *) src=$PAK ;;
    esac
    check "$src" 18689235 5906e5998fc3d896ddaf5e6a62e03abb
    # Every file in the pak 32-bit aligned (64 bytes, quake/tools/alignpak.py);
    # the source's time, so that a new run doesn't make sync send it again
    python3 -I "$TOP/quake/tools/alignpak.py" "$src" "$CARD/QUAKE/id1/pak0.pak" > /dev/null
    touch -r "$src" "$CARD/QUAKE/id1/pak0.pak"
    if [ -n "$ARGS" ]; then
        echo "$ARGS" > "$CARD/QUAKE/m20args.txt"
    fi
    GAMES+=(Quake)
else
    echo "Quake left out: no PAK0.PAK (see quake/data/README.md)" >&2
fi

if [ -n "$DESCENT" ] || [ $DOWNLOAD = 1 ]; then
    say "Descent"
    if [ -z "$DESCENT" ]; then   # downloaded unless it's there already
        DESCENT=$TOP/descent/data
        "$TOP/descent/tools/get_data.sh" "$DESCENT"
    fi
    check "$DESCENT/descent.hog" 2339773 cf1caf9c7a0681de80fac8cb593b33eb
    check "$DESCENT/descent.pig" 5092871 f8dc0f2b3ee8baa2c622f57b470fe147
    program descent descent DESCENT             # 320 x 240
    make -C "$TOP/descent" -j"$(nproc)" -s RES=640x360
    cp -p "$TOP/descent/build-640x360/descent.bin" "$CARD/DESC640.BIN"
    mkdir -p "$CARD/DESCENT"
    cp -p "$DESCENT/descent.hog" "$DESCENT/descent.pig" "$CARD/DESCENT/"
    music descent "$TOP/descent/tools/make_music.sh" "$DESCENT/descent.hog"
    GAMES+=(Descent)
else
    echo "Descent left out: no data (--descent DIR, or allow the download)" >&2
fi

if [ -n "$SHOCK" ]; then
    say "System Shock"
    check "$SHOCK/DATA/CITMAT.RES" 105834 e8727598d54c360eff5916b9b1570082
    check "$SHOCK/DATA/ARCHIVE.DAT" 613566 d290ef2e3c4fe605473d7cf0b65a96dc
    program sshock sshock SSHOCK
    "$TOP/sshock/tools/put_data.sh" "$SHOCK" "${SHOCK_OPTS[@]}" --to "$CARD"
    music shock "$TOP/sshock/tools/make_music.sh" "$SHOCK"
    GAMES+=("System Shock")
else
    echo "System Shock left out: no data (--shock DIR, see sshock/data/README.md)" >&2
fi

if [ -n "$OPENLARA" ]; then
    say "OpenLara"
    for f in TITLE.PKD GYM.PKD LEVEL1.PKD LEVEL2.PKD TITLE.SCR; do
        [ -f "$OPENLARA/$f" ] || { echo "missing: $OPENLARA/$f (see openlara/data/README.md)" >&2; exit 1; }
    done
    program openlara openlara OPENLARA          # 320 x 240
    make -C "$TOP/openlara" -j"$(nproc)" -s RES=640x360
    cp -p "$TOP/openlara/build-640x360/openlara.bin" "$CARD/LARA640.BIN"
    mkdir -p "$CARD/OPENLARA"
    cp -p "$OPENLARA"/*.PKD "$OPENLARA/TITLE.SCR" "$CARD/OPENLARA/"
    [ ! -f "$OPENLARA/TRACKS.AD4" ] || cp -p "$OPENLARA/TRACKS.AD4" "$CARD/OPENLARA/"
    GAMES+=(OpenLara)
else
    echo "OpenLara left out: no data (--openlara DIR, see openlara/data/README.md)" >&2
fi

say "Card: $CARD"
echo "${GAMES[*]:-no games}: $(find "$CARD" -type f | wc -l) files, $(du -sh --apparent-size "$CARD" | cut -f1)"
echo "To the card in the board, sending only what changed: core/tools/sdput/sdput.py sync $CARD"
[ $IMAGE = 1 ] || exit 0

say "Image"
# (made with the firmware's own FatFs, core/tools/sdimg)
make -C "$TOP/core/tools/sdimg" -s
if [ -z "$SIZE" ]; then   # the partition's 4 MB offset, the files, 5% for exFAT, 32 MB spare
    used=$(du -sm --apparent-size "$CARD" | cut -f1)
    SIZE=$(((4 + used * 105 / 100 + 32 + 63) / 64 * 64))
fi
IMG=$OUT/m20-sd.img
rm -f "$IMG"
"$TOP/core/tools/sdimg/build/sdimg" "$IMG" "$SIZE" "$CARD" M20
echo "Write it to a card (all of the card's contents are lost) with, e.g.,"
echo "  sudo dd if=$IMG of=/dev/sdX bs=4M conv=fsync status=progress"
