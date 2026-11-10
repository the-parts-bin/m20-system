# Builds the m20's artefacts (see README.md):
#   make              the core firmware, the game ports and the board tools
#   make bitstream    the FPGA bitstream (the Gowin IDE: GOWIN_HOME, default ~/gowin/IDE)
#   make flash        writes the bitstream and firmware to the board's flash
#   make sdcard       the SD card: sdcard/out/card and sdcard/out/m20-sd.img
#                     (sdcard/make_sdcard.sh; its options in SDCARD="...")
#   make sync         sends what changed in sdcard/out/card to the card in the board
#   make clean
# The parts are git submodules; a missing one is checked out first.

GAMES := quake descent sshock openlara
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

sync: submodules
	core/tools/sdput/sdput.py sync sdcard/out/card

clean:
	$(MAKE) -C core/firmware clean
	for d in $(GAMES) $(TOOLS); do $(MAKE) -C $$d clean; done

.PHONY: all submodules firmware $(GAMES) tools bitstream flash sdcard sync clean
