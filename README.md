# m20: a RISC-V computer on the Tang Nano 20K

m20 is a small computer built in the FPGA of Sipeed's Tang Nano 20K (a Gowin
GW2AR-18): a VexiiRiscv CPU with a single-precision FPU at 54 MHz, the
FPGA's 8 MB of embedded SDRAM, a hardware span engine, 720p HDMI video and
the SD card slot. It runs Quake, with its textured spans drawn by the span
engine.

## Repositories

This repository ties the parts together: each is a repository of its own,
included here as a git submodule, so clone with `--recursive` (or run
`git submodule update --init` afterwards; `make` does that too).

| Directory | Repository | Contents |
|---|---|---|
| [`core/`](core/) | m20-core | the SoC: RTL, boot firmware, the runtime the programs link with (`runtime/`), the board tools |
| [`quake/`](quake/) | m20-quake | Quake, from quakegeneric: the port and the span engine's driver |

A new game goes in beside them as `<game>/` (repository `m20-<game>`), and
into `GAMES` in the Makefile. It finds the core at `../core`.

## Building

`make` builds the firmware, the games and the board tools; `make bitstream`
the FPGA image, with the Gowin IDE; `make flash` writes both to the board. See
the top of the [Makefile](Makefile) and each part's README.

## License

Apache 2.0 for this repository (`LICENSE`); the parts have their own terms.
