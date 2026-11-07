# Builds the m20's artefacts (see README.md):
#   make              the core firmware, the game ports and the board tools
#   make bitstream    the FPGA bitstream (the Gowin IDE: GOWIN_HOME, default ~/gowin/IDE)
#   make flash        writes the bitstream and firmware to the board's flash
#   make clean
# The parts are git submodules; a missing one is checked out first.

GAMES := m20-quake
PARTS := m20-core $(GAMES)
TOOLS := m20-core/tools/sdput m20-core/tools/usbdiag

all: firmware $(GAMES) tools

# The submodules, if the repository was cloned without --recursive
submodules:
	@for p in $(PARTS); do [ -e $$p/.git ] || { git submodule update --init && break; }; done

firmware: submodules
	$(MAKE) -C m20-core/firmware

$(GAMES): submodules
	$(MAKE) -C $@

tools: submodules
	for d in $(TOOLS); do $(MAKE) -C $$d || exit 1; done

bitstream: submodules
	m20-core/build.sh --build

flash: submodules
	m20-core/build.sh --flash

clean:
	$(MAKE) -C m20-core/firmware clean
	for d in $(GAMES) $(TOOLS); do $(MAKE) -C $$d clean; done

.PHONY: all submodules firmware $(GAMES) tools bitstream flash clean
