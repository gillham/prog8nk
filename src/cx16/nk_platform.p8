;
; nk on the Commander X16 with a Calypso: the screen at any size, in ISO
; (the Makefile builds it with -encoding iso, and uilib.ISO is true then;
; without, it is PETSCII), and the text in banked RAM (uilib's page store,
; src/cx16/uilib_editstore.p8: up to 64 KB).
; In ISO the texts, nk.conf and the file names are ISO too.
; The ISO font gets box lines of nk's own (screen_start()).
;
; Overlay n is RAM bank n, and the banks behind the overlays are xmem's
; (the built files, nk_out).  The Calypso's net.bin is loaded into the
; bank socket_calypso_hw.netbank and called there by the socket library,
; whatever bank is chosen: net_setup() asks xmem for that bank, as the
; library's own choice, the top bank, is where xmem has what programs
; keep.  What chooses a bank itself (socket_calypso_hw, and diskio, which
; loads net.bin to $a000) cannot be in an overlay, which is at $a000 too.
; Run on an X16 with a Calypso (2026-12-10).
;
; The text's pages are used where they are: the page store chooses a
; page's bank and hands out addresses at $a000.  So it (uilib_store,
; uilib_pagemem, xpages) and what reads and writes a file through such
; an address (uilib.edit_load, edit_save, read_file_bytes,
; write_file_bytes) stay in main memory.  That leaves about 5.1 KB of main
; memory free (4.3 KB in the build with the control agent); the page
; store wants 1 KB of it, though it has no use for it here.  A text of
; 16 KB typed, saved, opened, changed and saved again was the same on
; the host (2026-12-10).
;
; src/uilib_features.p8 has a smaller buffer for the file picker,
; for the room in main memory.
;
; uilib keeps the screen under windows in banked RAM here (uilib
; 65a8f2b), so nk's log, as large as the screen, is put back too.
;
%import uilib

; nk's own commands, menus and the status line
%overlay 1, nk_platform, files, config, project, uilib.menu_run, uilib.menu_draw_item, uilib.menubar_run, uilib.shortcut_text, uilib.menubar_title, uilib.menubar_draw, uilib.menu_width, uilib.menu_next, uilib.menubar_find, uilib.menu_item_selectable, uilib.menu_set_shortcuts, uilib.menu_popup, uilib.statusline_draw, uilib.init, uilib.init_platform, uilib_pagemem.init, xpages.make
; dialogs and message boxes
%overlay 2, help, uilib.dialog_run, uilib.control_draw, uilib.dialog_next, uilib.control_focus, uilib.control_field, uilib.control_list, uilib.radio_count, uilib.control_focusable, uilib.control_key, uilib.dialog_hotkey, uilib.dialog_undo, uilib.dialog_default, uilib.msg_box, uilib.ask_save_changes, uilib.ask_replace, uilib.button_width
; input fields, lists, the file picker, the log and its view
%overlay 3, uilib.input_key, uilib.input_draw, uilib.input_command, uilib.input_swap_undo, uilib.input_insert, uilib.clipboard_put, uilib.input_delete, uilib.input_start, uilib.input_delete_selection, uilib.input_changing, uilib.input_selection, uilib.input_run, uilib.list_run, uilib.list_key, uilib.list_draw, uilib.list_top, uilib.drive_choose, uilib.file_save, uilib.files_read, uilib.file_pick, uilib.save_files, uilib.textbuf_drop, uilib.textview_run, uilib.textview_draw, uilib.textbuf_add, uilib.textbuf_append, uilib.text_byte, uilib.textbuf_open, uilib.text_write, uilib.text_line_next, uilib.text_line_prev, uilib.textview_down, uilib.textview_end, uilib.textview_up, uilib.textbuf_line, uilib.text_has_lines, uilib.text_cache_drop, uilib.textbuf_clear, uilib.text_use; building: the protocol
%overlay 4, build, socket
; the stream of banked RAM for the built files, xmem's regions (its
; copies are in xdev, in main memory), the control agent, and Find, Go
; to line and the build's errors (search; the store's part of them is in
; main memory).  (Not conv:
; the library's assembly, txt.print_uw, jumps into it.)
%overlay 5, xstream, uilib.write_file_open, uilib.draw_text, xmem, agent, search, uilib.edit_find, uilib.edit_find_forward, uilib.edit_match, uilib.edit_fold, uilib.edit_goto, uilib.edit_place, uilib.edit_line, uilib.edit_col, uilib.edit_count_lines, uilib.edit_find_backward
; drawing a window, and the editor's keys and drawing
%overlay 6, uilib.window, uilib.window_title, uilib.window_outline, uilib.window_shadow, uilib.window_clear, uilib.edit_run, uilib.edit_key, uilib.edit_show, uilib.edit_draw, uilib.edit_draw_row, uilib.save_rect, uilib.restore_rect, uilib.edit_init, uilib.edit_undo, uilib.statusline_command, uilib.key_command, uilib.draw_label, uilib.write_file_close, uilib.save_rect_copy, uilib.restore_rect_copy

nk_platform {
    %option ignore_unused

    ; the server's target for programs of this machine
    const uword TARGET = "cx16p8c"
    ; the character set, for the server: ISO (0), or PETSCII
    const ubyte CHARSET = if uilib.ISO 0 else 1

    ; before uilib.edit_init(): the name of the text's region in banked RAM
    sub text_setup() {
        uilib_pagemem.region_name = "nk_text"
    }

    ; where the memory for the text ends
    sub text_top() -> uword {
        return uilib.ram_top()
    }

    ; The ISO font has no lines for boxes, and the codes $80-$9f no
    ; characters at all: screen_start() draws box lines into the first of
    ; them, in the font that the video chip shows, and makes them uilib's
    ; theme.  A character is 8 bytes, a byte a row; the lines are two
    ; dots wide, in the middle, as PETSCII's are.
    const ubyte BOX = $80
    const ubyte UP = 1
    const ubyte DOWN = 2
    const ubyte LEFT = 4
    const ubyte RIGHT = 8
    ; which ways the line of each character goes: the corners (upper
    ; left, upper right, lower left, lower right), the two lines, the
    ; tees (facing down, up, right, left) and the cross
    ubyte[] box_ways = [DOWN | RIGHT, DOWN | LEFT, UP | RIGHT, UP | LEFT, LEFT | RIGHT, UP | DOWN,
                        LEFT | RIGHT | DOWN, LEFT | RIGHT | UP, UP | DOWN | RIGHT, UP | DOWN | LEFT,
                        UP | DOWN | LEFT | RIGHT]
    ; what the control agent says for them
    ubyte[] box_plain = ['+', '+', '+', '+', '-', '|', '+', '+', '+', '+', '+']
    uilib.Theme theme = [BOX, BOX + 1, BOX + 2, BOX + 3, BOX + 4, BOX + 4, BOX + 5, BOX + 5,
                         BOX + 6, BOX + 7, BOX + 8, BOX + 9, BOX + 10]

    sub screen_start() {
        if not uilib.ISO
            return
        ; the font's place in the video memory: the layer's tile base has
        ; the address's bits 16 to 11
        ubyte base = cx16.VERA_L1_TILEBASE
        ubyte bank = base >> 7
        uword at = mkword((base & $7c) << 1, 0) + (BOX as uword) * 8
        ubyte n, row
        for n in 0 to len(box_ways) - 1 {
            ubyte ways = box_ways[n]
            for row in 0 to 7 {
                ubyte dots = 0
                when row {
                    3, 4 -> {
                        if ways & LEFT != 0
                            dots = $f8
                        if ways & RIGHT != 0
                            dots |= $1f
                        if ways & (UP | DOWN) != 0
                            dots |= $18
                    }
                    0, 1, 2 -> {
                        if ways & UP != 0
                            dots = $18
                    }
                    else -> {
                        if ways & DOWN != 0
                            dots = $18
                    }
                }
                cx16.vpoke(bank, at, dots)
                at++
            }
        }
        main.style.theme = &&theme
    }

    ; before socket.init(), and after xmem.init(): a bank of xmem's for
    ; net.bin.  A region starts anywhere in a bank, so it is two banks
    ; long, and the bank is the first whole one in it.  (Without one the
    ; socket library takes the top bank.)
    sub net_setup() {
        if socket_calypso_hw.netbank == 0 {
            long region = xmem.reserve("nk_net", 2 * xdev.BANK_SIZE)
            if region != 0
                socket_calypso_hw.netbank = xdev.bank_of(region + (xdev.BANK_SIZE - 1))
        }
    }

    ; Run: leaves nk and starts a program of the disk, as LOAD and RUN
    ; would.  A piece of code at LAUNCH, where the program does not come
    ; to lie, puts the machine's screen and vectors back, loads the file
    ; to its own address and jumps to the number of the SYS in its BASIC
    ; line.  The machine is reset when there is no such line, when the
    ; file cannot be loaded, and when the program returns.
    const uword LAUNCH = $0400
    const uword LAUNCH_LENGTH = LAUNCH + $b0
    const uword LAUNCH_DEVICE = LAUNCH + $b1
    const uword LAUNCH_NAME = LAUNCH + $b2      ; 17 bytes
    sub launch(str name, ubyte device) {
        @(LAUNCH_LENGTH) = strings.copy(name, LAUNCH_NAME)
        @(LAUNCH_DEVICE) = device
        %asm {{
            ldx  #0
-           lda  _code,x
            sta  p8b_nk_platform.p8c_LAUNCH,x
            inx
            cpx  #_end-_start
            bne  -
            jmp  p8b_nk_platform.p8c_LAUNCH
_code       .logical p8b_nk_platform.p8c_LAUNCH
_start      sei
            jsr  $ff8a          ; RESTOR: the KERNAL's vectors
            jsr  $ff81          ; CINT: the screen
            lda  #$8f
            jsr  $ffd2          ; and PETSCII, not ISO
            cli
            lda  p8b_nk_platform.p8c_LAUNCH_LENGTH
            ldx  #<p8b_nk_platform.p8c_LAUNCH_NAME
            ldy  #>p8b_nk_platform.p8c_LAUNCH_NAME
            jsr  $ffbd          ; SETNAM
            lda  #1
            ldx  p8b_nk_platform.p8c_LAUNCH_DEVICE
            ldy  #1             ; to the file's own address
            jsr  $ffba          ; SETLFS
            lda  #0
            jsr  $ffd5          ; LOAD
            bcs  _fail

            ; the BASIC line of the program: SYS and its number
            lda  $0805
            cmp  #$9e
            bne  _fail
            lda  #0
            sta  _addr
            sta  _addr+1
            tax
_space      inx
            lda  $0805,x
            cmp  #$20
            beq  _space
_digit      sec
            sbc  #$30
            cmp  #10
            bcs  _go
            pha
            ; ten times what there is, and the digit
            asl  _addr
            rol  _addr+1
            lda  _addr
            sta  _twice
            lda  _addr+1
            sta  _twice+1
            asl  _addr
            rol  _addr+1
            asl  _addr
            rol  _addr+1
            clc
            lda  _addr
            adc  _twice
            sta  _addr
            lda  _addr+1
            adc  _twice+1
            sta  _addr+1
            pla
            clc
            adc  _addr
            sta  _addr
            bcc  +
            inc  _addr+1
+           inx
            lda  $0805,x
            jmp  _digit
_go         lda  _addr
            ora  _addr+1
            beq  _fail
            lda  #4             ; BASIC's ROM bank, as with SYS
            sta  $01
            jsr  _run
_fail
            stz  $01            ; the KERNAL's bank, for its reset
            jmp  ($fffc)
_run        jmp  (_addr)
_addr       .word 0
_twice      .word 0
_end        .cerror _end > p8b_nk_platform.p8c_LAUNCH_LENGTH, "the launch code is too long"
            .here
        }}
    }

    ; a row of the screen, as screen codes (for the control agent)
    sub screen_row(ubyte row, uword dest) {
        ubyte col
        for col in 0 to uilib.screen_width - 1 {
            ubyte char = txt.getchr(col, row)
            ; (the box lines of screen_start(): as characters of the text)
            if uilib.ISO and char >= BOX and char < BOX + len(box_plain)
                char = box_plain[char - BOX]
            dest[col] = char
        }
    }

    ; the modifier keys of the control agent's keys: not on this machine
    ; yet (uilib asks the KERNAL for them here)
    sub key_modifiers(ubyte mods) {
    }

    sub screen_stop() {
    }
}
