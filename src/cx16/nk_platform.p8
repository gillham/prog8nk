;
; nk on the Commander X16 with a Calypso: the screen at any size, in
; PETSCII, or in ISO when built with -encoding iso (uilib.ISO is true
; then: the Makefile's X16_ENCODING, which also says what ISO still
; lacks), and the text in main memory (the gap buffer).  In ISO the
; texts, nk.conf and the file names are ISO too.
;
; Overlay n is RAM bank n.  The Calypso's net.bin is loaded into the bank
; that is chosen when socket.init() runs, and is called at $a000 with that
; bank chosen: net_setup() chooses bank 1 for it, so the overlays start at
; bank 2.  What calls net.bin (socket, socket_calypso_hw) cannot be in an
; overlay, which is at $a000 itself, and neither can diskio, which loads
; net.bin there.  Run on an X16 with a Calypso (2026-12-10).
;
; The text is not in the page store as on the C64: its pages would be
; mapped at $a000 and leave their bank chosen, where net.bin has to be.
;
; uilib keeps the screen under windows in main memory here (4 KB: not
; enough for a window as large as an 80 column screen, which is then not
; put back; the editor draws anew after nk's log and build window).
;
%import uilib

; nk's own commands, menus and the status line
%overlay 2, files, config, uilib.menu_run, uilib.menu_draw_item, uilib.menubar_run, uilib.shortcut_text, uilib.menubar_title, uilib.menubar_draw, uilib.menu_width, uilib.menu_next, uilib.menubar_find, uilib.menu_item_selectable, uilib.menu_set_shortcuts, uilib.menu_popup, uilib.statusline_draw
; dialogs and message boxes
%overlay 3, uilib.dialog_run, uilib.control_draw, uilib.dialog_next, uilib.control_focus, uilib.control_field, uilib.control_list, uilib.radio_count, uilib.control_focusable, uilib.control_key, uilib.dialog_hotkey, uilib.dialog_undo, uilib.dialog_default, uilib.msg_box, uilib.ask_save_changes, uilib.ask_replace, uilib.button_width
; input fields, lists, the file picker, the log and its view
%overlay 4, uilib.input_key, uilib.input_draw, uilib.input_command, uilib.input_swap_undo, uilib.input_insert, uilib.clipboard_put, uilib.input_delete, uilib.input_start, uilib.input_delete_selection, uilib.input_changing, uilib.input_selection, uilib.input_run, uilib.list_run, uilib.list_key, uilib.list_draw, uilib.list_top, uilib.drive_choose, uilib.file_save, uilib.files_read, uilib.file_pick, uilib.save_files, uilib.textbuf_drop, uilib.textview_run, uilib.textview_draw, uilib.textbuf_add, uilib.textbuf_append, uilib.text_byte, uilib.textbuf_open, uilib.text_write, uilib.text_line_next, uilib.text_line_prev, uilib.textview_down, uilib.textview_end, uilib.textview_up, uilib.textbuf_line, uilib.text_has_lines, uilib.text_cache_drop, uilib.textbuf_clear, uilib.text_use; building: the protocol
%overlay 5, build
; the stream of banked RAM for the built files, numbers as text, and the
; text store's undo.  (Not the network: socket calls net.bin, which is at
; the overlays' address, in bank 1, so it and socket_calypso_hw stay in
; main memory.)
%overlay 6, xstream, conv, uilib_store.undo, uilib_store.copy_out, uilib.write_file_open, uilib.draw_text
; drawing a window, and the editor's keys and drawing (the text itself,
; uilib_store, stays in main memory)
%overlay 7, uilib.window, uilib.window_title, uilib.window_outline, uilib.window_shadow, uilib.window_clear, uilib.edit_run, uilib.edit_key, uilib.edit_show, uilib.edit_draw, uilib.edit_draw_row, uilib.edit_load, uilib.edit_save

nk_platform {
    %option ignore_unused

    ; the server's target for programs of this machine
    const uword TARGET = "cx16p8c"
    ; the character set, for the server: ISO (0), or PETSCII
    const ubyte CHARSET = if uilib.ISO 0 else 1

    ; before uilib.edit_init(): nothing
    sub text_setup() {
    }

    ; where the memory for the text ends
    sub text_top() -> uword {
        return uilib.ram_top()
    }

    sub screen_start() {
    }

    ; before socket.init(): the bank for net.bin
    sub net_setup() {
        cx16.rambank(1)
    }

    ; a row of the screen, as screen codes (for the control agent)
    sub screen_row(ubyte row, uword dest) {
        ubyte col
        for col in 0 to uilib.screen_width - 1
            dest[col] = txt.getchr(col, row)
    }

    ; the modifier keys of the control agent's keys: not on this machine
    ; yet (uilib asks the KERNAL for them here)
    sub key_modifiers(ubyte mods) {
    }

    sub screen_stop() {
    }
}
