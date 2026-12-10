; nk's copy of uilib's switches for the Commander X16: as uilib's own (at
; 65a8f2b; it has to have every constant of that file), with half the
; file picker's buffer, for the room in main memory, where the text is.
%import xmem
%import keyboard

uilib_features {
    %option ignore_unused

    ; ---- extended memory ----

    ; Keep the screen under menus, dialogs and lists in extended memory
    ; (the REU on the C64 and the C128, the banked RAM of the X16, the
    ; MEGA65's, through the compiler's xmem) instead of the SAVE_SIZE buffer in main memory, and the text
    ; buffers opened with textbuf_open().  The default is on when the
    ; program has overlays in extended memory (xmem.OVERLAYS): it needs the
    ; REU then anyway, and has xmem's code already.  Set it to true to use
    ; the REU without overlays; then the program checks with xmem.require()
    ; after uilib.init() and stops when it says no.  On a machine whose
    ; library has no extended memory (xmem.AVAILABLE false) it does nothing.
    const bool USE_XMEM = xmem.OVERLAYS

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
    ; (nk: half of uilib's)
    const uword FILES_BUFFER_SIZE = 1024
    const ubyte FILES_MAX = 64
}
