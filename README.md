# m20: a RISC-V computer on the Tang Nano 20K

m20 is a small computer built in the FPGA of Sipeed's Tang Nano 20K (a Gowin
GW2AR-18): a VexiiRiscv CPU with a single-precision FPU at 60 MHz, the
FPGA's 8 MB of embedded SDRAM, a hardware span engine, 1280 × 720 HDMI
video with sound, two USB ports for keyboards and mice, and the SD card
slot. It is the successor of m9b (the same SoC on the Tang Nano 9K).

It runs four games, each with its textured walls drawn by the span engine
(Quake's monsters and weapon too), measured on the board at 60 MHz
(Descent's at 54 MHz, before 60 MHz became the mainline):

| Game | Screen | Span engine | CPU only |
|---|---|---|---|
| Quake | 640 × 360 | 15 fps (`timedemo demo1`) | 3.7 fps |
| Descent | 640 × 360 | 21 fps (level 1) | 6 fps |
| System Shock | 640 × 480 (its SVGA mode) | 18 fps (level 1) | 5 fps |
| Tomb Raider (TRX) | 640 × 360 | 13 fps (Vilcabamba timedemo), 20 fps (Lost Valley) | 3 fps |

All four run 640 pixels wide, a clear step up from m9b, where the games ran
at their original 320 × 200. Each part's README has the details and what's
still missing.

## Getting started

**You need:** a Tang Nano 20K, a microSD card (exFAT; 1 GB holds everything
with music), an HDMI monitor that takes 1280 × 720, and for the games a USB
keyboard (and a mouse for System Shock). The board has no USB host
sockets: wire one or two USB-A sockets to its pins, D− and D+ on pins 41
and 42 (port 0) and 54 and 56 (port 1), 5 V and ground beside them, with
15 kΩ from each data line to ground ([core/README.md](core/README.md#usb-host)).

1. **Once per board: the HDMI clock.** The picture's clock comes from the
   board's MS5351 clock generator, which is off as shipped. On the board's
   USB serial port (the BL616's second interface, 115200 baud) press
   Ctrl+X, Ctrl+C, Enter for its console and type `pll_clk O0=74250K -s`
   (`-s` keeps it over power cycles; `choose uart` leaves the console).
   Without it there's no picture.
2. **Build and flash** (Linux; needs `gcc-riscv64-unknown-elf`,
   `picolibc-riscv64-unknown-elf`, Python 3, `openFPGALoader` and Gowin EDA
   V1.9.11.03 Education for the bitstream): `git clone --recursive`, then
   `make`, `make bitstream` and `make flash`. Everything goes into the
   board's SPI flash: the FPGA's bitstream and the firmware.
3. **The SD card:** put each game's data in its `data/` directory (each
   one's `data/README.md` says what; Quake's and Descent's shareware data
   are downloaded), run `make sdcard`, and write `sdcard/out/m20-sd.img`
   to the card (below).
4. **Power up:** the board tests itself, plays a chime and shows a browser
   of the card's programs (`QUAKE.BIN`, `DESCENT.BIN`, `DESC640.BIN`,
   `SSHOCK.BIN`, `TOMB1.BIN`); arrows and Enter on a USB
   keyboard or the serial terminal start one. `core/tools/run.py PROGRAM.bin`
   uploads and runs a program over the serial port instead, and then acts
   as a terminal. A keyboard and mouse on the computer work over the serial
   port too (`core/README.md`, Keyboard and mouse over the serial port). Each port's
   README lists its keys; on the terminal, Ctrl-K switches the span engine off
   and on in Descent, System Shock and Tomb Raider.
   Quake starts with its demo loop (Esc for the menu) unless the card has
   `QUAKE/m20args.txt` (`make sdcard SDCARD="--args ..."`); the games keep
   their settings and saves on the card.

**One board, two systems:** `./switch.sh xt` turns the board into the
[PC XT](https://github.com/the-parts-bin/tang20k-pcxt) and `./switch.sh m20`
back into the m20, by writing the images last built to its flash. It
expects the XT's directory, `tang20k-pcxt`, beside this one (or in `PCXT`).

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
| [`trx/`](trx/) | m20-trx | Tomb Raider: TRX (the decompiled original, branch `m20`), with a software renderer, an m20 platform layer and the span engine (depth test, edge walk) |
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
CD version (`sshock/data/SSHOCK`), Tomb Raider the game's `DATA/`
directory (`trx/data/DATA`, see [trx/data/README.md](trx/data/README.md)). Descent's and System Shock's music is rendered
from the games' own files (core's `tools/midirender`) and kept in
`sdcard/out/music/`. `make sync` writes what changed to the card in the
board, without taking it out (core's `tools/sdput`).

## Running the games on a PC

Each game also builds as a 32-bit x86 Linux program from the same game and
port sources (`gcc-multilib`; `libsdl2-dev:i386` for a window): the span
engine is emulated in C (`core/firmware/span_emu.c`, the same pixels and
depths as the hardware), and the program is laid out as on the board, its
image, heap and the engine's buffers in the 8 MB at 0x800000, with the
board's heap size. What doesn't fit on the board doesn't fit here, and the
emulator reports what the engine would draw differently. It's for trying
changes before they go to a board, not for playing (the clock is virtual by
default, the same on every run).

```
make && make sdcard          # the board's builds (the heap sizes) and the card's files
make host                    # the PC builds
host/run.sh quake +map e1m1  # or descent, descent320, trx, sshock
M20_WINDOW=1 host/run.sh sshock                     # play it in a window
M20_STEPS=600 M20_SHOTS=300,600 host/run.sh trx      # headless, two screenshots
```

`host/run.sh` runs a game on `sdcard/out/card`'s files (`M20_CARD`
otherwise), and puts what the game writes (settings, saves, screenshots)
in `host/out/GAME/`, never in the card's tree. `M20_STEPS=N` stops after
frame N, `M20_SHOTS=a,b` saves those frames, `M20_WINDOW=1` opens a window
for Quake and System Shock (keyboard and mouse); TRX opens one unless
`M20_STEPS`, Descent unless given a script. In a window the game runs at
real speed with sound, your keys go to the USB keyboard the port reads,
and F12 saves a picture. Headless, Descent and System Shock run from
scripts of timed keys and screenshots (`descent/tools/host/level1.txt`;
`sshock/tools/host/newgame.txt`, Shock's default, and `audiolog.txt`). At the exit each
game prints the emulator's counters: `zero_spans`, `z_layout` and
`z_stale` should be 0. The game's own README has the rest (its keys,
scripts and checks).

## License

Apache 2.0 for this repository (`LICENSE`); the parts have their own terms.
