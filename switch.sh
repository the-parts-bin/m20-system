#!/usr/bin/env bash
# Makes the board the m20 or the PC XT: writes that system's bitstream and
# what it keeps at 1 MB (the m20's firmware, the XT's ROMs) to the board's
# flash, and restarts it. The flash has room for one of them at a time. It
# writes the images as last built, and builds nothing.
#
# Usage: switch.sh m20|xt [--board BUS:DEV] [--dry-run]
#   --board BUS:DEV   which board, when several are plugged in (lsusb's numbers)
#   --dry-run         only show the commands
# Environment: PCXT, the XT's directory (default: tang20k-pcxt beside this one)
set -euo pipefail

usage() { sed -n '2,/^set /{/^set /d;s/^# \{0,1\}//;p}' "$0"; }
die() { echo "switch: $*" >&2; exit 1; }

HERE=$(dirname "$(realpath "$0")")
PCXT=${PCXT:-$HERE/../tang20k-pcxt}
SYSTEM="" BOARD="" DRY=0
while [ $# -gt 0 ]; do
    case $1 in
    m20 | xt) [ -z "$SYSTEM" ] || die "one system at a time"; SYSTEM=$1 ;;
    --board) [ $# -gt 1 ] || die "--board needs BUS:DEV"; BOARD=$2; shift ;;
    --dry-run) DRY=1 ;;
    -h | --help) usage; exit 0 ;;
    *) echo "switch: unknown option $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

case $SYSTEM in
m20)
    BITSTREAM=$HERE/core/impl/pnr/m20.fs
    DATA=$HERE/core/firmware/firmware.img
    HINT="make bitstream firmware" ;;
xt)
    BITSTREAM=$PCXT/impl/pnr/pcxt.fs
    DATA=$PCXT/build/roms.bin
    HINT="make roms bitstream, in the XT's directory (PCXT=...)" ;;
*) usage >&2; exit 1 ;;
esac
# (both before anything is written: half a system doesn't start)
for f in "$BITSTREAM" "$DATA"; do
    [ -s "$f" ] || die "no $f: build it first ($HINT)"
done

# The boards: the BL616 shows itself as an FT2232 made by SIPEED
boards=()
for d in /sys/bus/usb/devices/*; do
    [ -e "$d/idVendor" ] || continue
    [ "$(cat "$d/idVendor" "$d/idProduct" | tr -d '\n')" = 04036010 ] || continue
    grep -qi sipeed "$d/manufacturer" 2> /dev/null || continue
    boards+=("$(cat "$d/busnum"):$(cat "$d/devnum")")
done
[ ${#boards[@]} -gt 0 ] || die "no board found: is it plugged in?"
if [ -z "$BOARD" ]; then
    [ ${#boards[@]} -eq 1 ] || die "several boards (${boards[*]}): choose one with --board"
    BOARD=${boards[0]}
else
    [[ " ${boards[*]} " = *" $BOARD "* ]] || die "no board at $BOARD (there: ${boards[*]})"
fi

run() {
    echo "+ $*"
    [ "$DRY" = 1 ] || "$@" || die "writing failed, so the board may not start. Replug it and run this again."
}
LOADER=(openFPGALoader -b tangnano20k --busdev-num "$BOARD" -f --verify)
echo "switch: the board at $BOARD becomes the $SYSTEM"
run "${LOADER[@]}" "$BITSTREAM"
run "${LOADER[@]}" -r --file-type bin -o 0x100000 "$DATA"
[ "$DRY" = 1 ] || echo "switch: done, the $SYSTEM is starting"
