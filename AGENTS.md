# AGENTS

## Setup check

Before any Prog8 work, check that `.prog8-reference/VERSION` exists.  If it
does not, the reference files have not been downloaded yet: stop and ask
the user to run `python3 setup.py` (or `py setup.py` on Windows) from the
repository root, or offer to run it yourself.  Do not continue without
the reference files.

The programs are built with p8p8, the program `p8c` in the path.  Its
library is in `~/.local/lib/p8p8`, its documentation for writing programs
in `~/.local/share/doc/p8p8`.

This project gets its libraries with p8lib.  Run "p8lib docs" for a list of
libraries and the location of their documentation.

## Agent skills

The author of the Prog8 compiler has created agent skill files for writing
software with Prog8 and 6502 assembler.

Note that any file references in the skills files below are relative
to the `.prog8-reference` directory.

Read `.prog8-reference/.agents/skills/prog8-coder/SKILL.md` when writing or
reviewing Prog8 code (skip this if your tool already loaded it as a skill).

Only read `.prog8-reference/.agents/skills/asm6502-coder/SKILL.md`
when writing or debugging `%asm`, `asmsub`, `extsub`, or `.asm` code.

## Prog8 project

- This project is **Network Kompile** (`nk`): a tool for the C64 (C64
  Ultimate / Ultimate 64) and the Commander X16 (Calypso) that sends a
  project's source files, listed in `file.nk`, to a compile server on a
  modern machine and receives the built program or the compiler's errors.
  `README.md` describes `file.nk` and the protocol.
- The server is `nkd.py` in the separate `../prog8nkd` project (its own
  repository).  Its `PROTOCOL.md` is the protocol, version 2 (records
  with a type and a length; the server converts the character sets);
  `nkc/nkc.py` there is a client in Python and `test_nkd.py` its tests.
  nk (`src/nk.p8`, the block `build`) speaks it.  `src/nkcli.p8` speaks
  version 1, which is `nkd_v1.py` there.  `nkctl.py` there is the
  control program of nk's agent (`PROTOCOL.md`, "The control agent").
- The next step is a combined tool with a user interface: nk with
  **uilib** (windows, menus, dialogs, lists, text views, an editor).
  `docs/UILIB.md` says what nk needs to know about it.
- Libraries come from **p8lib** (`p8lib.toml`, pinned in `p8lib.lock`):
  - `socket` (github.com/p8ug/prog8socket): the BSD socket style network
    library.  `docs/SOCKETS.md` here says what nk needs to know about it.
  - `uilib` (github.com/p8ug/prog8uilib): the text user interface
    library.  `docs/UILIB.md` here says what nk needs to know about it,
    and which uilib commits the lock does not have yet.
  - `p8lib srcdirs -target c64` prints the directories of the pinned
    clones (under `~/.local/share/p8lib/clones/`); each clone is the
    whole repository, so a library's `docs/` and `README.md` are next to
    its `src/`.  Read them there, never edit them: changes go to the
    library's own repository.
- This project uses `make` with the `Makefile`:
  - `make` builds nk, `build/nkc64.prg` and `build/nkcx16.prg`, each with
    its overlays in a `.non` file beside it, and prints what they take of
    memory (`-meminfo`); and `build/nkclic64.prg` and
    `build/nkclicx16.prg`, the first, command line nk (`src/nkcli.p8`),
    which speaks the first protocol.
  - The `-srcdirs` come from `p8lib srcdirs -target <t> -own` (this
    project's `src` and `src/<t>` first, then the libraries').  A module
    here replaces a library's of the same name where the library allows
    it (`src/c64/uilib_editstore.p8`).
  - `make disk` writes `build/nk.d81` (the C64 program as `nk`, and
    `nkc64.non`); `make emu-c64` runs it in VICE with an REU.  VICE has no
    network: Build then says so in the log.
  - `make test` puts the new program and overlays into the test disk of
    the C64 Ultimate (`/USB0/nktest.d81`, fetched, changed and sent back,
    so that what was saved on it stays) and mounts it on drive 8.
  - `make test-auto` (`tools/autotest.sh`) is a whole build on the C64
    Ultimate with no key pressed: nkd started here, the autostart build
    of nk (`test/auto/nk_features.p8`), and the program that nk wrote on
    its disk compared with the server's.  It needs `../prog8nkd` and
    leaves `/USB0/nkauto.d81` mounted.
  - `make test-agent` (`tools/agenttest.sh`) drives nk on the C64
    Ultimate through its control agent (`src/nk_agent.p8`, in the build
    with `test/agent/nk_features.p8`): `nkctl.py` of `../prog8nkd` runs
    `test/agent/build.nkctl`, which types a program, saves it and builds
    it, and prints nk's screen as text.  Write such a script to try a
    change of the user interface on the machine; the commands are at the
    top of `nkctl.py`.  It leaves `/USB0/nkagent.d81` mounted.
    `SCRIPTS=test/agent/search.nkctl tools/agenttest.sh c64` (or `x16`)
    runs another script in place of those: that one checks Find, Go to
    line, the cursor's position and the build's errors (its build fails
    on purpose, so the comparison at the end says no).
    `test/agent/project.nkctl` checks a project of two files the same
    way.
  - `make test-agent-x16` is the same on the Commander X16 (a Calypso,
    reached with `caly`): the program is run with `caly run --hard`, its
    overlays and `nk.conf` go to the SD card.  A newer caly (`caly.new` here) failed
    to download files that are there; with such a one the test does not
    compare.  The X16
    has no screenshot: `screen` in a script of `nkctl.py` is how to see
    it.
  - There is no `make check` yet.  For a quick check run `p8c -check` with
    the same `-target` and `-srcdirs` as the Makefile.
- `prog8c` (the reference compiler) can be a second opinion on code that
  does not use p8p8's own features (overlays, `xmem`).

## Repository rules

- The program goes in `src/`: `src/nk.p8`, and target specific code in a
  target directory, in a file named after the module with `_platform.p8`
  appended (`src/c64/nk_platform.p8`, imported with `%import nk_platform`).
  The platform file also has the target's list of overlays.
- After a change to nk, look at `make`'s memory lines: the C64's main
  program has to end below $ac00 (the font is at $b000, and the text's
  cache needs a page or more), and an overlay holds 4064 bytes.
- A feature for tests is a constant of `src/nk_features.p8`, which a
  test build replaces with its own file (`test/auto`, `test/agent`: each
  has every constant).  Check that the ordinary build's memory does not
  grow by it: a `defer` in an `if` of such a constant stays in the
  program.
- On the X16 an overlay is at $a000, as banked data and the Calypso's
  `net.bin` are: code that chooses a RAM bank itself
  (`socket_calypso_hw`), loads to $a000 (`diskio`) or uses mapped memory
  stays in main memory, whatever `p8c -overlayinfo` says.  `socket` can
  be in an overlay.  The banks behind the overlays are xmem's: ask it
  for memory there (`nk_platform.net_setup()` does for `net.bin`).  The
  X16's main program has to end some kilobytes below $9f00: what is left
  is the room for the text.
- Run (`build.run_program()`, `nk_platform.launch()`) ends nk: a piece
  of code in low memory ($0334 on the C64, $0400 on the X16) loads the
  built program and jumps to the address of the SYS in its BASIC line.
  A script of `nkctl.py` that uses it ends with "nk closed the agent's
  connection": look at the machine (the C64's screen; on the X16 let the
  program write a file and fetch it with `caly download`).
- Try to keep code portable between the C64 and the X16; ask when unsure.
- Commit only when the user asks.

# Agent context

## Prog8 language overview

The `.prog8-reference` directory holds the Prog8 and 6502 assembler portions
of the upstream Prog8 compiler repository: agent skills, docs, the grammar,
the standard library and example code.  It is generated by `setup.py` to
match the installed `prog8c` version, which is recorded in
`.prog8-reference/VERSION`.

The syntax of the Prog8 language is documented in an ANTLR4 grammar file.
If a syntax question isn't answered by an existing skill file or a `-check`
message, grep `.prog8-reference/parser/src/main/antlr/Prog8ANTLR.g4` for the rule.

There is documentation in `.prog8-reference/docs/source` and below is a
table of the most relevant files to view.
Do not blindly read all of the files.  Use the command below, replacing `libraries.rst`
with the appropriate file, to see the section headers.

`awk 'NR>1 && /^[\^\*=~-]+$/ && prev ~ /^[A-Za-z]/ {print (NR-1) ": " prev} {prev=$0}' .prog8-reference/docs/source/libraries.rst`

|Filename|
|--------|
|`compiling.rst`|
|`libraries.rst`|
|`programming.rst`|
|`structpointers.rst`|
|`targetsystem.rst`|
|`variables.rst`|


## Prog8 context files

These files in `.context/` must only add what the upstream skills don't
already cover.

| Filename                       |Status|Description|
|--------------------------------|------|-----------|
| `modules.md`         |partial|Prog8 standard library modules|
| `versions.md`         |partial|Prog8 compiler versions and their features|

Only look in `.context/versions.md` if there is a possible compiler bug.

### Finding context
- When grepping in `.prog8-reference` add `--include=*.p8` to limit the
searches to only Prog8 source code.
- A compact list of every library module, subroutine and signature for
each target is in
`.prog8-reference/docs/source/_static/symboldumps/skeletons-<target>.txt`.
Grep it rather than reading it whole.

## Prog8 standard library code

The preferred way to search the standard library is `prog8c -libsearch`
with a quoted regex:
- `prog8c -libsearch 'sub\s+print\s?\('` finds the definitions of `print`.
- `prog8c -libsearch 'txt\.print_ub'` finds uses of `txt.print_ub`.

Normally it is not necessary, but `prog8c -libdump build/` dumps the
library source for the exact compiler in use into `build/prog8lib-*`.
Run `make clean` first if a different compiler version was used before,
so only one matching directory exists.

The library source is also in `.prog8-reference/compiler/res/prog8lib/`
(never read whole files), but it may not match the `prog8c` binary if
the compiler was changed after `setup.py` was run, so trust `-libsearch`
and `-libdump` results over it.

When using versions of `prog8c` older than v12.2, warn the user and ask if they
want to proceed with the older version of the compiler.

## Prog8 sample code
Do not blindly read whole example files.  Use `grep`.

Directories with some example code written in Prog8:
- `.prog8-reference/examples/`
- `.prog8-reference/benchmark-program/`
- `.prog8-reference/benchmark-c/`
- `.prog8-reference/compiler/test/arithmetic/`
- `.prog8-reference/compiler/test/comparisons/`

## Testing on hardware

See `docs/SOCKETS.md`, "Testing on a C64 Ultimate".  Ask before changing
any existing tests.
