# Builds the m20's artefacts (see README.md):
#   make              the core firmware, the game ports and the board tools
#   make bitstream    the FPGA bitstream (the Gowin IDE: GOWIN_HOME, default ~/gowin/IDE)
#   make flash        writes the bitstream and firmware to the board's flash
#   make sdcard       the SD card: sdcard/out/card and sdcard/out/m20-sd.img
#                     (sdcard/make_sdcard.sh; its options in SDCARD="...")
#   make sync         sends what changed in sdcard/out/card to the card in the board
#   make host         the games' PC builds (the span engine emulated), run with
#                     host/run.sh GAME on sdcard/out/card's files (see README.md)
#   make clean
# The parts are git submodules; a missing one is checked out first.

GAMES := quake descent sshock trx
PARTS := core $(GAMES)
TOOLS := core/tools/sdput core/tools/usbdiag

all: firmware $(GAMES) tools

# The submodules, if the repository was cloned without --recursive
submodules:
	@for p in $(PARTS); do [ -e $$p/.git ] || { git submodule update --init && break; }; done

firmware: submodules
	$(MAKE) -C core/firmware

$(GAMES): submodules
	$(MAKE) -C $@

tools: submodules
	for d in $(TOOLS); do $(MAKE) -C $$d || exit 1; done

bitstream: submodules
	core/build.sh --build

flash: submodules
	core/build.sh --flash

sdcard: submodules
	sdcard/make_sdcard.sh $(SDCARD)

# The PC builds take the board's heap size from its ELF: the board's first
host: firmware $(GAMES)
	$(MAKE) -C quake host
	$(MAKE) -C descent host RES=640x360
	$(MAKE) -C descent host
	$(MAKE) -C trx host
	$(MAKE) -C sshock host

sync: submodules
	core/tools/sdput/sdput.py sync sdcard/out/card

clean:
	$(MAKE) -C core/firmware clean
	for d in $(GAMES) $(TOOLS); do $(MAKE) -C $$d clean; done

.PHONY: all submodules firmware $(GAMES) tools bitstream flash sdcard host sync clean
