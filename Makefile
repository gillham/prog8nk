#
# Simple Makefile for a Prog8 program.
#

# Cross-platform removal command
ifeq ($(OS),Windows_NT)
    CLEAN = del /Q build\* 
    CP = copy
    RM = del /Q
    MD = mkdir
else
    CLEAN = rm -f build/*
    CP = cp -p
    RM = rm -f
    MD = mkdir -p
endif

PCC=p8c
PCCARGS=-asmlist

# nk (the editor with menus), and nkcli (the first, command line nk, which
# speaks the first protocol)
PROGS	= build/nkc64.prg build/nkcx16.prg build/nkclic64.prg build/nkclicx16.prg

# A disk image for the C64 with nk and its overlays (nkc64.non, which the
# program reads from the disk it was loaded from).
DISK	= build/nk.d81

# nk on the X16 is in ISO (uilib.ISO, with p8c's -encoding iso): its
# texts, nk.conf and file names are ISO then.  For PETSCII:
#   make X16_ENCODING=
X16_ENCODING = -encoding iso

# REU size in KB for the emulator
EMU_REUSIZE = 16384

# (p8lib.lock too: a new version of a library is a reason to build again)
SRCS	= $(wildcard src/*.p8) p8lib.lock

# The -srcdirs of a target: "p8lib srcdirs -own" puts this project's src
# and src/<target> before the libraries', so src/c64/uilib_editstore.p8 is
# used in place of uilib's (which uilib's p8lib.toml allows).
all: build $(PROGS)

build:
	$(MD) build

build/nkc64.prg: src/nk.p8 $(SRCS) $(wildcard src/c64/*)
	dirs=$$(p8lib srcdirs -target c64 -own) || exit 1; \
	$(PCC) $(PCCARGS) -meminfo -target c64 -srcdirs "$$dirs" -o $@ $<

# (rewritten when X16_ENCODING is another than at the last build, so that
# the X16's programs are built again then)
build/x16.encoding: FORCE | build
	@echo "$(X16_ENCODING)" | cmp -s - $@ || echo "$(X16_ENCODING)" > $@

FORCE:

build/nkcx16.prg: src/nk.p8 $(SRCS) $(wildcard src/cx16/*) build/x16.encoding
	dirs=$$(p8lib srcdirs -target cx16 -own) || exit 1; \
	$(PCC) $(PCCARGS) -meminfo -target cx16 $(X16_ENCODING) -srcdirs "$$dirs" -o $@ $<

build/nkclic64.prg: src/nkcli.p8 src/c64/nkcli_platform.p8 p8lib.lock
	dirs=$$(p8lib srcdirs -target c64 -own) || exit 1; \
	$(PCC) $(PCCARGS) -target c64 -srcdirs "$$dirs" -o $@ $<

build/nkclicx16.prg: src/nkcli.p8 src/cx16/nkcli_platform.p8 p8lib.lock
	dirs=$$(p8lib srcdirs -target cx16 -own) || exit 1; \
	$(PCC) $(PCCARGS) -target cx16 -srcdirs "$$dirs" -o $@ $<

# the C64's disk: the program as "nk", and its overlays under the name the
# program asks for
disk: $(DISK)

$(DISK): build/nkc64.prg
	c1541 -format "nk,01" d81 $@ -write build/nkc64.prg nk -write build/nkc64.non nkc64.non

# The disk on a C64 Ultimate: $(TEST_DISK) on its USB stick, mounted on
# drive A (device 8), writable.  "make test" keeps what is on that disk (an
# nk.conf, sources, what a test saved): it unmounts the disk, fetches it
# (build/nktest.d81), puts the new program and overlays in it in place of
# the old ones, sends it back and mounts it.  Without a disk there yet it
# starts from build/nk.d81.  "make test-fresh" starts from build/nk.d81
# in any case.  Then on the C64: LOAD"NK",8 and RUN.
# c64u finds the machine by its config file or C64U_HOST; C64U_DEVICE
# names one of several.
TEST_DISK = /USB0/nktest.d81
TEST_LOCAL = build/nktest.d81
C64U	= c64u $(if $(C64U_DEVICE),--device $(C64U_DEVICE))

test: $(DISK)
	-$(C64U) drives unmount a
	$(RM) $(TEST_LOCAL)
	$(C64U) fs download $(TEST_DISK) $(TEST_LOCAL) || $(CP) $(DISK) $(TEST_LOCAL)
	-c1541 $(TEST_LOCAL) -delete nk -delete nkc64.non
	c1541 $(TEST_LOCAL) -write build/nkc64.prg nk -write build/nkc64.non nkc64.non -list
	$(C64U) fs upload $(TEST_LOCAL) $(TEST_DISK)
	$(C64U) drives mount a $(TEST_DISK) --type d81 --mode readwrite

# A build on the C64 Ultimate with no key pressed: the autostart build of
# nk (test/auto/nk_features.p8 in place of src's), a disk with it and a
# source, and nkd on this machine.  See tools/autotest.sh.  It leaves
# /USB0/nkauto.d81 on drive A: "make test" puts the test disk back.
build/nkautoc64.prg: src/nk.p8 $(SRCS) $(wildcard src/c64/*) test/auto/nk_features.p8
	dirs=$$(p8lib srcdirs -target c64 -own) || exit 1; \
	$(PCC) $(PCCARGS) -target c64 -srcdirs "$(CURDIR)/test/auto:$$dirs" -o $@ $<

test-auto: build build/nkautoc64.prg
	tools/autotest.sh

# nk with the control agent (test/agent/nk_features.p8; src/nk_agent.p8):
# it connects to nkctl.py of ../prog8nkd, which types keys into it and
# reads its screen.  "make test-agent" (tools/agenttest.sh) runs a script
# of such keys on the C64 Ultimate: a text typed, saved, built with nkd
# on this machine, and the program compared with the server's.  It leaves
# /USB0/nkagent.d81 on drive A.
build/nkagentc64.prg: src/nk.p8 $(SRCS) $(wildcard src/c64/*) test/agent/nk_features.p8
	dirs=$$(p8lib srcdirs -target c64 -own) || exit 1; \
	$(PCC) $(PCCARGS) -meminfo -target c64 -srcdirs "$(CURDIR)/test/agent:$$dirs" -o $@ $<

build/nkagentcx16.prg: src/nk.p8 $(SRCS) $(wildcard src/cx16/*) test/agent/nk_features.p8 build/x16.encoding
	dirs=$$(p8lib srcdirs -target cx16 -own) || exit 1; \
	$(PCC) $(PCCARGS) -meminfo -target cx16 $(X16_ENCODING) -srcdirs "$(CURDIR)/test/agent:$$dirs" -o $@ $<

test-agent: build build/nkagentc64.prg
	tools/agenttest.sh c64

# the same on a Commander X16 with a Calypso (caly): the files go to its
# SD card
test-agent-x16: build build/nkagentcx16.prg
	X16_CHARSET=$(if $(X16_ENCODING),CHARSET_ASCII,CHARSET_PETSCII) tools/agenttest.sh x16

test-fresh: $(DISK)
	-$(C64U) drives unmount a
	$(C64U) fs upload $(DISK) $(TEST_DISK)
	$(C64U) drives mount a $(TEST_DISK) --type d81 --mode readwrite

# nk in VICE, with an REU (no network there: Build says so in the log)
emu-c64: $(DISK)
	x64sc -default -keymap 1 -model ntsc -reu -reusize $(EMU_REUSIZE) -autostart $(DISK)

clean:
	$(CLEAN)

copy:
	caly upload binary/nk

emu:
	@echo ""
	x16emu -debug -quality best -scale 1 -nvram build/nvram.bin -fsroot build/
	@echo ""

run-c64: $(PROGS)
	c64u runners run-prg-upload build/nkc64.prg

run-cx16: $(PROGS)
	caly run --hard build/nkcx16.prg

#
# end-of-file
#
