# nk and uilib

What nk needs to know about `uilib` (github.com/p8ug/prog8uilib), the text
user interface library, for the combined tool: nk with menus, dialogs, a
log of the build and an editor.  Written from the uilib side (2026-12-09).
The library's own documentation is in its clone: `p8lib docs uilib`
prints its `README.md` (every widget, with examples), and `p8lib docs`
says where the clone is.  There are also `AGENTS.md` (its rules and how
it is tested) and the comment at the top of `src/uilib.p8`.

## Which version

`p8lib.lock` pins uilib at `0be2218`, which has all of this, and the
editor's position (`edit_line()`, `edit_col()`, `edit_on_move`),
`edit_goto()` and `edit_find()` (uilib's README, "The cursor's
position, go to, find"), which nk's block `search` uses: the position
on the menu bar, Find (CTRL-F), Find next (CTRL-G), Go to line (CTRL-L) and the
build's errors one after the other (F6).  What an
IDE-type tool needs came in these, since `8f085b9`:

- `6fa632c` Save as (`file_save()`), writing a text buffer to a file
  (`write_file_text()`), "Replace name?" and "Save the changes?" prompts.
- `ab7b7b8` the editor (`uilib_edit`, on p8vi's gap buffer), the drive
  chooser (`drive_choose()`), reading and writing files a piece at a time,
  and `ram_top()`.
- `346a13b` a failed write keeps the drive's message: `file_error()`
  (for example "26, write protect on,18,00").
- `98d08f6` the store's files and blocks renamed `uilib_...`, so that
  uilib follows p8lib's rules (p8lib does not update a library that
  breaks them).
- `ceec838` the OSCII font demo in the VIC-II's bank 2 when the program
  has overlays (see "Things to watch").
- `c6b0220` `p8lib.toml` names the README as uilib's documentation.
- `2bd7427` (and those before it since `c6b0220`) the page store: the
  editor's text in the REU; undo (`edit_undo()`); `edit_init()` returns a
  bool.
- `b8e63fc` `p8lib.toml` says which of uilib's modules a project may
  replace with its own (`uilib_features`, `uilib_editstore`).
- `45145fc` a key put in the KERNAL's buffer, or handed out at its GETIN
  vector, takes its modifiers from SHFLAG ($028d) while the scanner runs
  (see "Testing").
- `2194cc0` `make test`: `tools/uictl.py` runs nkctl's script commands
  against uilib's demos from outside (see "Testing").
- `8966da3` the editor's position, go to and find (see "Position, go
  to, find"); `edit_new()` and `edit_load()` reset everything but the
  yank buffer.
- `65e9fd6` a file's old version is scratched with `"s:name"` (see
  "The Commander X16").
- `56f22ae` the X16 with the keyboard scanner: ESC is STOP, its own
  cursor keys, tables for ISO.
- `0be2218` a key that closes the menus (`uilib.menu_close_key`, 0 by
  default), and C= with the open menu's own letter closes it.

nk's keys: C= (Alt on the X16) and a letter opens a menu, CTRL and a
letter is a command (`main.key_commands`, with `MOD_CTRL`), so the two
may share a letter: C=-F is the File menu, CTRL-F is Find.  C= with cursor
up or down moves a page (`search.page()`: the editor gives those keys
back), and so do the X16's Page up and Page down; not CTRL with them,
because cursor down with CTRL is the code of CTRL-Q.  STOP in the
editor asks before it ends nk.  F1 shows the keys (the block `help`,
with its text in its overlay: `%option overlay_data`); F8 opens the
menus without a modifier, which the agent's scripts need on the X16.
F8 closes them again (`uilib.menu_close_key`), and so does C= with the
open menu's own letter.  uilib takes CTRL-I and CTRL-X as Tab and back-Tab.

To close the menus with F8 too (uilib `0be2218`; the lock pins an older
one), nk sets the close key once at start-up:

```prog8
uilib.menu_close_key = uilib.KEY_F8
```

`menu_run()` then takes F8 as STOP: the menu closes and `menubar_run()`
returns 0, as it does for STOP.  The key is compared without its
modifiers, and pop-up menus close with it too.  From the same version,
C=-F with the File menu open closes it (before, it closed File and
opened it again); C= with another menu's letter still moves there.

A later uilib comes with `p8lib update`.

## Using it

```prog8
%import uilib
%import uilib_status        ; and uilib_files, uilib_edit ... as needed

main {
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED,
                         uilib.COLOR_DARK_GRAY, uilib.NULL]

    sub start() {
        uilib.init()
        defer uilib.done()      ; turns the C64's keyboard scanner off again
        txt.lowercase()
        txt.cls()
        ...
        ubyte key = uilib.getkey()      ; keys and uilib.key_mods (MOD_ bits)
    }
}
```

- Everything is in the block `uilib`; modules are `uilib_menu`,
  `uilib_input`, `uilib_list`, `uilib_dialog`, `uilib_status`,
  `uilib_text`, `uilib_files`, `uilib_edit`.  Unused subroutines cost
  nothing.
- The widgets are **modal**: `menubar_run()`, `list_run()`,
  `dialog_run()`, `msg_box()`, `file_pick()`, `file_save()`,
  `textview_run()` wait for keys and return a result, and put back the
  screen under them.  `edit_run()` returns any key it does not take.
- Strings are ordinary strings in the program's encoding (PETSCII), not
  `sc:` strings.  `uilib.screen_width` and `screen_height` give the size:
  lay windows out from them (the X16's screen is 80x60 by default).
- Keys follow **C64 OS**: C= is the command key (`uilib.MENU_MODS`), as
  in "C=-O open".  A program's key commands are a table of
  `uilib.KeyCommand` for `uilib.key_command(table, len, key)`.  On the
  C64 uilib reads the keyboard with p8c's `keyboard` scanner
  (`uilib.KEYBOARD`), which tells the two shift keys apart.
- **Feature switches** are constants in uilib's `src/uilib_features.p8`
  (`USE_XMEM`, `USE_CLIPBOARD`, the file list's size ...).  As with
  `socket_features.p8`: to change one, copy the whole file, with every
  constant, into this project's `src/`.
- **A module of this project in place of a library's** (such a copy, or
  `src/c64/uilib_editstore.p8`): `p8lib srcdirs -own` takes it when the
  library's `p8lib.toml` says the module may be replaced (uilib from
  `b8e63fc`), and stops with "the module ... is there twice" otherwise.

## What fits an nk tool

| nk needs | uilib has |
|---|---|
| the compiler's output, errors | a text buffer as a log: `textbuf_line(&&log, text)` keeps the last lines; `textview_run()` scrolls through it |
| choose `file.nk` or a source | `file_pick(title, "*.nk", ...)`; `drive_choose()` for the drive |
| edit a source | `uilib_edit`: `edit_load()`, `edit_run()`, `edit_save()`; `uilib_store.modified`; `file_error()` when a save fails |
| line:column, go to an error, find | `edit_line()`, `edit_col()`, `edit_on_move`; `edit_goto(line, col)`; `edit_find(pattern, forward, ignore_case)` |
| commands | a menu bar (`menubar_run()`), a status line of keys (`statusline_draw()`, `statusline_command()`), key commands |
| server address, port, settings | a dialog of input fields, check boxes, radio buttons (`dialog_run()`) |
| messages, "Save the changes?" | `msg_box()`, `ask_save_changes()` |

uilib's `demo/menus.p8` is shaped like such a tool already: a "make"
command writes lines to a log, F7 shows it, File, Open shows a file, and
File, Save log as writes the log.  `demo/edit.p8` is a small editor with
Open, Save, Save as, New and Quit.

## The editor and its store

- `uilib_edit` keeps the text in p8vi's text store, copied into uilib's
  `src/store/`, with uilib's names: the blocks `uilib_store`, `uilib_pos`
  and `uilib_fastmem`.  Whether the text was changed since it was loaded
  or saved is `uilib_store.modified`.
- There are two stores, and `uilib_editstore.p8` chooses one.  The
  default is the **gap buffer**, the text in main memory.  The **page
  store** keeps it in 1 KB pages in a kept region of the REU (through
  p8c's `xmem` and `xpages`), up to 64 KB, with undo and yank in pages
  too; of the memory given to `edit_init()` it takes up to four pages as
  a cache.  nk's C64 build has it: `src/c64/uilib_editstore.p8` is the
  one line `%import uilib_pagestore`.  The region's name is
  `uilib_pagemem.region_name` (nk: "nk_text", set in
  `nk_platform.text_setup()` before `edit_init()`), its size
  `uilib_pagemem.pages_wanted` (80 pages at most, the default).  It costs
  about 6.5 KB more code than the gap buffer and 768 bytes of buffers.
- `edit_init()` returns false when there is no REU or no room in it;
  `xmem.require()` then says what is missing.
- `uilib.edit_undo()` undoes the last run of typing or deleting, and
  redoes it when called again; false when there is nothing to undo.
- For other files kept in the REU (a "ramdisk" of sources and binaries):
  `xmem.keep(name, size)` regions, with the text copied out of the editor
  with `uilib_store.chunk_read()` (as `edit_save()` does) and back with
  `read_room()` / `read_done()` (as `edit_load()` does).
- The store has `uilib.EDIT_MARKS` marks; the program gives nothing (an
  older uilib wanted `main.BUFFER_MARKS`).
- The text goes in the memory after the program:
  `uilib.edit_init(sys.progend(), uilib.ram_top())`.  `ram_top()` is the
  top of usable main memory ($cfe0 on the C64, $c000 with overlays,
  $a000 while BASIC's ROM is in, as with floats; $9f00 on the X16).

### Position, go to, find

uilib's README, "The cursor's position, go to, find", has them in full;
its `demo/edit.p8` uses them (the block `search`: C=-F, C=-G, C=-H,
C=-L and the line:column on the message row).

- `uilib.edit_line()` and `edit_col()`: the cursor's line and column,
  from 1.  Cheap after every key: `edit_line()` counts on from the line
  it counted last, and from the start only when the text changed above
  it.  It uses the store's change tracking (`uilib_store.change_start`)
  and calls `change_reset()`, so nk should not use that tracking itself.
- Before `edit_run()` waits for a key it looks whether the cursor moved
  or the text changed.  If so it sets `uilib.edit_moved` (the program
  clears it) and calls the subroutine at `uilib.edit_on_move` (0: none),
  which can draw the position.
- `uilib.edit_goto(line, col) -> bool`: a line past the end is the last
  line, a column past the end of a line its end.  A line outside the
  window is shown with a third of the window above it.  False only for
  an empty text.  For a compiler's "file:line:col".
- `uilib.edit_find(pattern, forward, ignore_case) -> bool`: 1 to
  `uilib.EDIT_FIND_MAX` (32) characters within a line.  Forward it finds
  the first match after the cursor, backward the last one before it,
  and goes round the end of the text once.  The cursor goes to the
  start of the match; false leaves it where it was.  `ignore_case` folds
  PETSCII's two sets of capitals, and in ISO the Latin-1 letters too.
  nk has the dialog and keeps the pattern for "find next".  It reads the
  text through `uilib_store.copy_out()` into `uilib.edit_chars` (256
  bytes, main memory) and keeps no page's address, so it works with the
  page store on the X16.

### Several texts, one at a time

The store holds one text.  To go back to a file where the user was:

```prog8
uword line = uilib.edit_line()
uword col = uilib.edit_col()
void uilib.edit_load("b.p8")
...
void uilib.edit_load("a.p8")
void uilib.edit_goto(line, col)
```

`edit_load()` and `edit_new()` empty the undo log, put the marks at the
start, scroll back to the left, and clear `edit_cut` and what
`edit_line()` and the up and down keys remember.  The store's yank
buffer stays.  `uilib_store.modified` is false after `edit_load()`,
`edit_new()` and a `edit_save()` that was written; true after typing,
deleting or `edit_undo()`, also an undo back to the saved text (the
store does not know where the save was).

### Keys the editor gives back

`edit_run()` takes only the cursor keys, Home, CLR, DEL, Return and the
characters ($20-$7e, $a0-$ff), and none of them with C=/Alt or CTRL
held.  Every other key comes back with `uilib.key_mods` still set: any
key with C= (Alt on the X16) or CTRL, STOP, F1-F8, Tab and back-Tab,
Insert, shift-Return, shift-STOP, and the X16's other keys (F9-F12,
End, Page up and down ...).  The same on the C64 with the scanner and on
the X16 in PETSCII and in ISO.  Shift with a letter types the capital.
The list per machine is in uilib's README, "Keys that come back to the
program".

### Sizes and overlays

Bytes, C64 / X16; p8c leaves out what is not called, so there is no
switch:

| Part | Subroutines | C64 | X16 |
|---|---|---|---|
| always | `edit_note_move` (in `edit_run`) | 111 | 111 |
| position | `edit_line`, `edit_col`, `edit_count_lines` | 350 | 345 |
| go to | `edit_goto`, `edit_place`, the store's `line_offset`, `prev_line` | 590 | 585 |
| find | `edit_find`, `edit_find_forward`, `edit_find_backward`, `edit_match`, `edit_fold` (and `edit_place`) | 1070 | 1045 |

With the page store the position also brings in the store's
`line_number` and a larger `line_offset`: about 430 bytes more.

All of these may be in an overlay, on the C64 and the X16, except
`edit_note_move`, which calls `edit_on_move` through `call()` and stays
in the main program.  The subroutine at `edit_on_move` may be in an
overlay (its address is then p8c's thunk).  The store's own routines
(`uilib_store.line_offset`, `line_number`, `prev_line`) may be in an
overlay on the C64 but not on the X16, where the page store maps its
pages at $a000, the overlays' window.  uilib's demo has, in its C64 REU
build:

    %overlay 2, uilib.edit_find, uilib.edit_find_forward, uilib.edit_find_backward, uilib.edit_match, uilib.edit_fold, uilib.edit_goto, uilib.edit_place, uilib.edit_line, uilib.edit_col, uilib.edit_count_lines, uilib.input_run, uilib_store.line_offset, uilib_store.line_number, uilib_store.prev_line

## Memory

uilib's editor demo, which has the dialogs, file picker, Save as and the
editor (`45145fc`): the C64 build, with the gap buffer, ends at $8501,
which leaves about 18 KB for the text up to $cfe0 (1 KB of it for undo).
The C64's REU build, with the page store and its file commands in an
overlay, ends at $b400: three of the cache's 1 KB pages fit below the
overlays' window at $c000, and the text, up to 64 KB, is in the REU.  On
the X16 the room is about 9 KB (main memory ends at $9f00).  Fixed buffers are about 5 KB of it on
the C64 and 7 KB on the X16 (the screen save buffer, 2 KB, 4 KB on the
X16; the file picker's names, 2 KB).  With the socket library added the
C64 will be tight: the REU (`USE_XMEM`, overlays) or the page store for
the text are the ways out.  The X16's banked RAM is not used yet.

### nk's own numbers (2026-12-09)

`make` prints them (`-meminfo`).  C64: the main program ends at $a4ff,
below the font at $b000, which leaves four pages for the text's cache;
twelve overlays (`src/c64/nk_platform.p8` has the list and says what is in
each), 34 KB in `nkc64.non`.  X16: six overlays (RAM banks 1 to 6, 8 KB
each; `src/cx16/nk_platform.p8`), the page store with its pages in banked
RAM, used where they are (up to 64 KB of text; about 5.1 KB of main memory
are left).  The page store and what reads or writes a file through a
page's address stay in main memory there.  Without overlays neither fits.
Besides uilib's widgets, the overlays have the socket library (its two
parts in two overlays: together they are over 4 KB), `diskio`, `xrects`,
`xstream`, the font and the page store's setup.

Only public subroutines can be named in an `%overlay` list: most of the
page store's undo code is private and stays in main memory.  A size for
each block and subroutine comes from `p8c -overlayinfo` when the program
builds; when it is too long to build, from the labels file of an assembly
without the size check.

## Things to watch

- **p8c's `defer` bug** (fixed in p8c, 2026-12-09): with two or more
  `defer`s in a program (nk has `defer socket.close_all()` and `defer
  uilib.done()`), an older p8c kept every unused subroutine that had a
  `defer`.  If a build is larger than it should be with an older p8c,
  look for `prog8_invoke_defers` of unused subs in the `.asm`.
- **The interrupt**: the C64's keyboard scanner puts its own routine in
  the KERNAL's interrupt vector (CINV, $0314; `keyboard.on()` in
  `uilib.init()`): the scan, then the KERNAL's clock (`UDTIM`, which also
  looks at STOP) and the end of its routine at $ea7e, without the
  KERNAL's own keyboard scan, so SHFLAG and the KERNAL's buffer are left
  to programs.  If the socket driver or nk needs an interrupt routine of
  its own, it has to call `keyboard.step()` from it instead (p8c's `lib/docs/keyboard.md`, "A
  program with an interrupt routine of its own").
- **The REU**: uilib keeps saved screens there in an REU build
  (`USE_XMEM`, on when the program has overlays) through p8c's `xmem`,
  which shares the REU between whoever uses it.  Not yet checked: that
  the socket library takes its REU space through `xmem` too (its
  `docs/reu-requirements.md` and `docs/overlays.md`).
- **Overlays and the screen**: on the C64 the overlay window is
  $c000-$cfdf.  A program that moves the screen (for a font) cannot put
  it at $c800 then; uilib's `demo/oscii.p8` uses the VIC-II's bank 2
  instead (font at $b000, screen at $b800) and stops the build if they
  are in the window.  The overlays are in a second file, `<name>.non`,
  which has to be on the disk the program is loaded from.
- uilib's files go through the KERNAL on device `uilib.current_drive`
  (`diskio.drivenumber`).  The file picker and `edit_load()` read the disk,
  not the network.
- On a C64 Ultimate the editor has run (typing, Save as, saving to a
  disk image); the drive chooser has only run in VICE.  A disk image
  uploaded to the Ultimate is mounted write protected: save to one
  mounted from USB (uilib's sessions use `/USB0/test.d64` on drive 8).

## Testing

uilib's demos run in VICE with keys typed by `-keybuf`; its `AGENTS.md`,
"Testing Prog8 source code changes", has the command line.  Give VICE
`-keymap 1` on every launch.  A build with overlays starts from a disk
image that has its `.non` file (uilib's `make emu-c64reu DEMO=oscii`).  The network parts need the C64 Ultimate (see
`docs/SOCKETS.md`); the user loads builds onto it.

Since `45145fc` a key from the KERNAL's buffer takes its modifiers from
SHFLAG ($028d) while the scanner runs (uilib's README, "Keys from a test
(C64, VIC-20)"): so C=-S or shift with a cursor key can be typed from
outside.  nk's control agent does it that way (`src/nk_agent.p8` hands
the key out at the KERNAL's GETIN vector and `nk_platform.key_modifiers()`
writes SHFLAG): `key c=-s shift-left` in a script of `nkctl.py`, see
`make test-agent` in `AGENTS.md`.  The key goes out through the GETIN
vector, not through the KERNAL's buffer at $0277/$c6, so the README's
ten-key limit does not apply (the agent takes 64 keys per record).
Right shift cannot be given; cursor left and up are their own codes.

uilib tests its own demos with the same script commands: its
`tools/uictl.py` (`key`, `type`, `line`, `wait`, `expect`, `absent`,
`screen`, `sleep`, `quit`; no `info`) types into a program from outside,
through the KERNAL's buffer and SHFLAG, and reads screen memory: in VICE
through its binary monitor, or on the Ultimate through `c64u`.  `make
test` in uilib runs `test/<demo>.uictl` on its C64 and C64 REU builds
(uilib's README, "Testing with uictl").  A script for nkctl runs under
uictl too while it does not use `info`, so a piece of nk's user
interface can be tried in VICE without the network, if the program
reads its keys with the scanner.

## The Commander X16

nk first ran on an X16 on 2026-12-10 (uilib `2194cc0`); what it found is
fixed in `27c5e76`, `d68eff0`, `b11c919` and `65a8f2b`, which the lock
has:

- The screen under windows is kept in banked RAM there (`65a8f2b`:
  `uilib.SAVE_COPY`, 16 KB of xmem's, a row at a time through a small
  buffer), so a window as large as the 80 by 60 screen (nk's log) is put
  back.  Before, it was a buffer of 4 KB in main memory.
- The page store's page 0 is at `xpages.aligned()` (`65a8f2b`): no page
  lies across two banks, wherever xmem puts the region.
- **Box lines in ISO**: the ISO font has none, and uilib's ISO themes
  are of `+`, `-` and `|`.  nk draws its own into the font in the video
  memory (`nk_platform.screen_start()`: the codes $80 to $8a, which ISO
  leaves empty; 8 bytes a character at the layer's tile base, $1f000)
  and makes them its theme.  The control agent's screen has `+`, `-` and
  `|` for them.  Not copied from the ROM's PETSCII font: its place there
  is not a fixed one, and the lines are easily made.  Seen in the
  emulator and run on the X16 (2026-12-10).
- **Scratching the old file** (fixed in `65e9fd6`): `write_file_open()`
  used `"s0:name"`.  The X16's DOS does not delete the named file for
  that, and the file that was written before is gone afterwards (a
  program of 40 lines shows it, in PETSCII and in ISO).  It is
  `"s:name"` now, as the compiler's diskio has it.  In nk this lost a
  text's file when nk.conf was written after it (the settings, the
  project); `test/agent/project.nkctl` passes on the X16 with the fix
  (2026-12-10).
- **ISO**: a program built with `p8c -encoding iso` has `uilib.ISO` true,
  and `uilib.init()` switches the screen (uilib's README, "ISO on the
  Commander X16").  nk is built so for the X16 (the Makefile's
  `X16_ENCODING`; empty for PETSCII): no `txt.lowercase()`, character
  set 0 to the server, the host name as it is.  Its texts, `nk.conf` and
  file names are ISO.  `make test-agent-x16` passes so since `b11c919`,
  which has uilib's DOS commands (the scratch, `",s,w"`) in PETSCII; before,
  every save failed with `00,OK,00,00`.  (The compiler's diskio writes
  in an ISO program as it is.)
- The agent cannot give a key its modifiers there: uilib asks the KERNAL
  (`kbdbuf_get_modifiers`) after each key.
