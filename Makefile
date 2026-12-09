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

PROGS	= build/nkc64.prg build/nkcx16.prg

all: build $(PROGS)

build:
	$(MD) build

build/nkc64.prg: src/nk.p8 src/c64/nk_platform.p8
	dirs=$$(p8lib srcdirs -target c64 -own) || exit 1; \
	$(PCC) $(PCCARGS) -target c64 -srcdirs "$$dirs" -o $@ $<

build/nkcx16.prg: src/nk.p8 src/cx16/nk_platform.p8
	dirs=$$(p8lib srcdirs -target cx16 -own) || exit 1; \
	$(PCC) $(PCCARGS) -target cx16 -srcdirs "$$dirs" -o $@ $<

clean:
	$(CLEAN)

copy:
	caly upload binary/nk

emu:
	@echo ""
	x16emu -debug -quality best -scale 1 -nvram build/nvram.bin -fsroot build/
	@echo ""

run:	$(PROGS)
	caly run --hard build/main.prg

#
# end-of-file
#
