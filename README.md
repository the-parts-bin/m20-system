# m20: a RISC-V computer on the Tang Nano 20K

m20 is a small computer built in the FPGA of Sipeed's Tang Nano 20K (a Gowin
GW2AR-18): a VexiiRiscv CPU with a single-precision FPU at 54 MHz, the
FPGA's 8 MB of embedded SDRAM, a hardware span engine, 1280 × 720 HDMI
video with sound, two USB ports for keyboards and mice, and the SD card
slot. It is the successor of m9b (the same SoC on the Tang Nano 9K).

It runs four games, each with its textured walls drawn by the span engine
(measured on the board):

| Game | Screen | Span engine | CPU only |
|---|---|---|---|
| Quake | 640 × 360 | about 12 fps (`timedemo demo1`) | |
| Descent | 640 × 360 | 21 fps (level 1) | 6 fps |
| System Shock | 640 × 480 (its SVGA mode) | 10 fps (level 1) | 5 fps |
| Tomb Raider (OpenLara) | 640 × 360 | 27 fps (the Caves) | 10 fps |

Descent, System Shock and OpenLara also build at 320 × 240 (or 320 × 200);
at 640 × 360 they're faster, because a 320-wide frame has to be doubled in
software. Each part's README has the details and what's still missing.

## Repositories

This repository ties the parts together: each is a repository of its own,
included here as a git submodule, so clone with `--recursive` (or run
`git submodule update --init` afterwards; `make` does that too).

| Directory | Repository | Contents |
|---|---|---|
| [`core/`](core/) | m20-core | the SoC: RTL, boot firmware, the runtime the programs link with (`runtime/`), the board tools |
| [`quake/`](quake/) | m20-quake | Quake, from quakegeneric: the port and the span engine's driver |
| [`descent/`](descent/) | m20-descent | Descent 1 (D1X Rebirth 0.40), from the m9b's port (m9b-descent), with the span engine |
| [`sshock/`](sshock/) | m20-sshock | System Shock (Shockolate), from the m9b's port (m9b-sshock), at 640 × 480 with the span engine |
| [`openlara/`](openlara/) | m20-openlara | Tomb Raider: OpenLara's fixed-point engine (the GBA renderer, in RGB565), with an m20 platform layer and the span engine |
| [`sdcard/`](sdcard/) | (here) | `make_sdcard.sh`: the SD card's files and image |

A new game goes in beside them as `<game>/` (repository `m20-<game>`), and
into `GAMES` in the Makefile. It finds the core at `../core`.

## Building

`make` builds the firmware, the games and the board tools; `make bitstream`
the FPGA image, with the Gowin IDE; `make flash` writes both to the board. See
the top of the [Makefile](Makefile) and each part's README.

## The SD card

`make sdcard` (or `sdcard/make_sdcard.sh [options]`, `--help` lists them)
builds the games and collects their data into `sdcard/out/card/`, the card's
files, and `sdcard/out/m20-sd.img`, a disk image with one exFAT partition:

    sudo dd if=sdcard/out/m20-sd.img of=/dev/sdX bs=4M conv=fsync status=progress

No game data is in the repositories; each game's `data/README.md` says
what goes there, and a game whose data is missing is left out. Quake needs
the shareware `PAK0.PAK` from Quake 1.06 (`quake106.zip`), by default from
`quake/data/download/` (see [quake/data/README.md](quake/data/README.md)),
or given with `--pak PAK0.PAK` or `--pak quake106.zip`. Descent's shareware
data is downloaded if it isn't in `descent/data/`. System Shock needs the
CD version (`sshock/data/SSHOCK`), OpenLara Tomb Raider's packed levels
(`openlara/data/OPENLARA`). Descent's and System Shock's music is rendered
from the games' own files (core's `tools/midirender`) and kept in
`sdcard/out/music/`. `make sync` writes what changed to the card in the
board, without taking it out (core's `tools/sdput`).

## License

Apache 2.0 for this repository (`LICENSE`); the parts have their own terms.
