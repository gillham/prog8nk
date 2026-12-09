# nk and uilib

What nk needs to know about `uilib` (github.com/p8ug/prog8uilib), the text
user interface library, for the combined tool: nk with menus, dialogs, a
log of the build and an editor.  Written from the uilib side (2026-12-09).
The library's own documentation is in its clone: `p8lib docs uilib`
prints its `README.md` (every widget, with examples), and `p8lib docs`
says where the clone is.  There are also `AGENTS.md` (its rules and how
it is tested) and the comment at the top of `src/uilib.p8`.

## Which version

`p8lib.lock` pins uilib at `c6b0220`, which has all of this.  What an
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

## What fits an nk tool

| nk needs | uilib has |
|---|---|
| the compiler's output, errors | a text buffer as a log: `textbuf_line(&&log, text)` keeps the last lines; `textview_run()` scrolls through it |
| choose `file.nk` or a source | `file_pick(title, "*.nk", ...)`; `drive_choose()` for the drive |
| edit a source | `uilib_edit`: `edit_load()`, `edit_run()`, `edit_save()`; `uilib_store.modified`; `file_error()` when a save fails |
| commands | a menu bar (`menubar_run()`), a status line of keys (`statusline_draw()`, `statusline_command()`), key commands |
| server address, port, settings | a dialog of input fields, check boxes, radio buttons (`dialog_run()`) |
| messages, "Save the changes?" | `msg_box()`, `ask_save_changes()` |

uilib's `demo/menus.p8` is shaped like such a tool already: a "make"
command writes lines to a log, F7 shows it, File, Open shows a file, and
File, Save log as writes the log.  `demo/edit.p8` is a small editor with
Open, Save, Save as, New and Quit.

## The editor and its store

- `uilib_edit` keeps the text in p8vi's text store, copied into uilib's
  `src/store/` (the gap buffer), with uilib's names: the blocks
  `uilib_store`, `uilib_pos` and `uilib_fastmem`.  Whether the text was
  changed since it was loaded or saved is `uilib_store.modified`.
- The store has `uilib.EDIT_MARKS` marks; the program gives nothing (an
  older uilib wanted `main.BUFFER_MARKS`).
- The text goes in the memory after the program:
  `uilib.edit_init(sys.progend(), uilib.ram_top())`.  `ram_top()` is the
  top of usable main memory ($cfe0 on the C64, $c000 with overlays,
  $a000 while BASIC's ROM is in, as with floats; $9f00 on the X16).

## Memory

uilib's editor demo, which has the dialogs, file picker, Save as and the
editor: the program is about 29-30 KB (the store about 3.5 KB of it), and
the room left for the text is about 20 KB on the C64, 13 KB in the C64's
REU build (it ends below the overlays' window at $c000) and 9 KB on the
X16 (main memory ends at $9f00).  Fixed buffers are about 5 KB of it on
the C64 and 7 KB on the X16 (the screen save buffer, 2 KB, 4 KB on the
X16; the file picker's names, 2 KB).  With the socket library added the
C64 will be tight: the REU (`USE_XMEM`, overlays) or the page store for
the text are the ways out.  The X16's banked RAM is not used yet.

## Things to watch

- **p8c's `defer` bug** (fixed in p8c, 2026-12-09): with two or more
  `defer`s in a program (nk has `defer socket.close_all()` and `defer
  uilib.done()`), an older p8c kept every unused subroutine that had a
  `defer`.  If a build is larger than it should be with an older p8c,
  look for `prog8_invoke_defers` of unused subs in the `.asm`.
- **The interrupt**: the C64's keyboard scanner goes into the interrupt
  with `sys.set_irq` (`keyboard.on()` in `uilib.init()`).  If the socket
  driver or nk needs an interrupt routine of its own, it has to call
  `keyboard.step()` from it instead (p8c's `lib/docs/keyboard.md`, "A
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
