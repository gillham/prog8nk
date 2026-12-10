;
; nk on the Commander X16 with a Calypso: the screen at any size, in ISO
; (the Makefile builds it with -encoding iso, and uilib.ISO is true then;
; without, it is PETSCII), and the text in banked RAM (uilib's page store,
; src/cx16/uilib_editstore.p8: up to 64 KB).
; In ISO the texts, nk.conf and the file names are ISO too.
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
; write_file_bytes) stay in main memory.  That leaves about 2 KB of main
; memory free (1.3 KB in the build with the control agent); the page
; store wants 1 KB of it, though it has no use for it here.  A text of
; 16 KB typed, saved, opened, changed and saved again was the same on
; the host (2026-12-10).
;
; src/cx16/uilib_features.p8 has a smaller buffer for the file picker,
; for the room in main memory.
;
; uilib keeps the screen under windows in main memory here (4 KB: not
; enough for a window as large as an 80 column screen, which is then not
; put back; the editor draws anew after nk's log and build window).
;
%import uilib

; nk's own commands, menus and the status line
%overlay 1, files, config, uilib.menu_run, uilib.menu_draw_item, uilib.menubar_run, uilib.shortcut_text, uilib.menubar_title, uilib.menubar_draw, uilib.menu_width, uilib.menu_next, uilib.menubar_find, uilib.menu_item_selectable, uilib.menu_set_shortcuts, uilib.menu_popup, uilib.statusline_draw
; dialogs and message boxes
%overlay 2, uilib.dialog_run, uilib.control_draw, uilib.dialog_next, uilib.control_focus, uilib.control_field, uilib.control_list, uilib.radio_count, uilib.control_focusable, uilib.control_key, uilib.dialog_hotkey, uilib.dialog_undo, uilib.dialog_default, uilib.msg_box, uilib.ask_save_changes, uilib.ask_replace, uilib.button_width
; input fields, lists, the file picker, the log and its view
%overlay 3, uilib.input_key, uilib.input_draw, uilib.input_command, uilib.input_swap_undo, uilib.input_insert, uilib.clipboard_put, uilib.input_delete, uilib.input_start, uilib.input_delete_selection, uilib.input_changing, uilib.input_selection, uilib.input_run, uilib.list_run, uilib.list_key, uilib.list_draw, uilib.list_top, uilib.drive_choose, uilib.file_save, uilib.files_read, uilib.file_pick, uilib.save_files, uilib.textbuf_drop, uilib.textview_run, uilib.textview_draw, uilib.textbuf_add, uilib.textbuf_append, uilib.text_byte, uilib.textbuf_open, uilib.text_write, uilib.text_line_next, uilib.text_line_prev, uilib.textview_down, uilib.textview_end, uilib.textview_up, uilib.textbuf_line, uilib.text_has_lines, uilib.text_cache_drop, uilib.textbuf_clear, uilib.text_use; building: the protocol
%overlay 4, build, socket
; the stream of banked RAM for the built files, xmem's regions (its
; copies are in xdev, in main memory), and the control agent.  (Not conv:
; the library's assembly, txt.print_uw, jumps into it.)
%overlay 5, xstream, uilib.write_file_open, uilib.draw_text, xmem, agent
; drawing a window, and the editor's keys and drawing
%overlay 6, uilib.window, uilib.window_title, uilib.window_outline, uilib.window_shadow, uilib.window_clear, uilib.edit_run, uilib.edit_key, uilib.edit_show, uilib.edit_draw, uilib.edit_draw_row, uilib.save_rect, uilib.restore_rect, uilib.edit_init, uilib.edit_undo, uilib.statusline_command, uilib.key_command, uilib.draw_label, uilib.write_file_close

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

    sub screen_start() {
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
