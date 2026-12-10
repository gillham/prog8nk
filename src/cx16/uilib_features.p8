; nk's copy of uilib's switches for the Commander X16: as uilib's own
; (at 2194cc0; it has to have every constant of that file), with USE_XMEM
; off.
;
; With overlays uilib's default is to keep the screen under windows in
; extended memory, which it copies from SCREEN_RAM and COLOR_RAM.  The X16
; has neither in main memory (both are 0 in uilib's cx16 platform), so
; windows were saved from, and put back into, the zero page and the stack.
; Off, the screen is kept in main memory (4 KB: not enough for a window as
; large as an 80 column screen, which is then not put back; nk draws anew
; after its log and its build window), and so is the log (1 KB).  Drop
; this file when uilib saves the X16's screen in extended memory.  The
; file picker's buffer is half of uilib's here, for the room.
%import xmem
%import keyboard

uilib_features {
    %option ignore_unused

    ; ---- extended memory ----

    ; Keep the screen under menus, dialogs and lists in extended memory
    ; (the REU on the C64 and the C128, through the compiler's xmem and
    ; xrects) instead of the SAVE_SIZE buffer in main memory, and the text
    ; buffers opened with textbuf_open().  The default is on when the
    ; program has overlays in extended memory (xmem.OVERLAYS): it needs the
    ; REU then anyway, and has xmem's code already.  Set it to true to use
    ; the REU without overlays; then the program checks with xmem.require()
    ; after uilib.init() and stops when it says no.  On a machine whose
    ; library has no extended memory (xmem.AVAILABLE false) it does nothing.
    const bool USE_XMEM = false

    ; bytes of extended memory for the screen under menus and dialogs:
    ; two for each character cell, and 12 more for each window
    const long XMEM_SAVE_SIZE = 16384

    ; ---- the keyboard ----

    ; read the keyboard with the compiler's scanner (keyboard) instead of
    ; the KERNAL, where the machine has one (keyboard.AVAILABLE: the C64
    ; for now): then the two shift keys are apart, so on the two cursor
    ; keys right shift gives the other direction and left shift selects,
    ; the modifiers are those held when the key went down, and CTRL-S
    ; comes through.  About 1 KB.  uilib.init() turns it on and
    ; uilib.done() off: a program calls done() before it ends.
    const bool USE_KEYBOARD = keyboard.AVAILABLE

    ; ---- parts that can be left out ----
    ; (the defaults leave out what the VIC-20, with 24 KB, can least spare)

    ; menus show the program's key commands beside their items
    ; (menu_set_shortcuts()): about 300 bytes of code
    const bool USE_SHORTCUTS = sys.target != 20

    ; input fields have the edit keys (C=-X/C/V/Z) and the clipboard:
    ; about 400 bytes of code, and CLIPBOARD_SIZE bytes
    const bool USE_CLIPBOARD = true
    const ubyte CLIPBOARD_SIZE = if sys.target == 20 64 else 128     ; with its 0

    ; ---- buffer sizes ----

    ; the file picker's names (each with a 0), and how many it shows
    ; (nk: half of uilib's, for the room in main memory)
    const uword FILES_BUFFER_SIZE = 1024
    const ubyte FILES_MAX = 64
}
