;
; nk on the Commander X16: the screen as it is (PETSCII), and the text in
; main memory (the gap buffer).
;
; Overlay n is RAM bank n.  The Calypso's net.bin is loaded into the bank
; that is chosen when socket.init() runs, and is called at $a000 with that
; bank chosen: net_setup() chooses bank 1 for it, so the overlays start at
; bank 2.  (Not tried on a machine yet: see docs/SOCKETS.md.)
;
%import uilib

; nk's own commands, menus and the status line
%overlay 2, files, config, uilib.menu_run, uilib.menu_draw_item, uilib.menubar_run, uilib.shortcut_text, uilib.menubar_title, uilib.menubar_draw, uilib.menu_width, uilib.menu_next, uilib.menubar_find, uilib.menu_item_selectable, uilib.menu_set_shortcuts, uilib.menu_popup, uilib.statusline_draw
; dialogs and message boxes
%overlay 3, uilib.dialog_run, uilib.control_draw, uilib.dialog_next, uilib.control_focus, uilib.control_field, uilib.control_list, uilib.radio_count, uilib.control_focusable, uilib.control_key, uilib.dialog_hotkey, uilib.dialog_undo, uilib.dialog_default, uilib.msg_box, uilib.ask_save_changes, uilib.ask_replace, uilib.button_width
; input fields, lists, the file picker, the log and its view
%overlay 4, uilib.input_key, uilib.input_draw, uilib.input_command, uilib.input_swap_undo, uilib.input_insert, uilib.clipboard_put, uilib.input_delete, uilib.input_start, uilib.input_delete_selection, uilib.input_changing, uilib.input_selection, uilib.input_run, uilib.list_run, uilib.list_key, uilib.list_draw, uilib.list_top, uilib.drive_choose, uilib.file_save, uilib.files_read, uilib.file_pick, uilib.save_files, uilib.textbuf_drop, uilib.textview_run, uilib.textview_draw, uilib.textbuf_add, uilib.textbuf_append, uilib.text_byte, uilib.textbuf_open, uilib.text_write, uilib.text_line_next, uilib.text_line_prev, uilib.textview_down, uilib.textview_end, uilib.textview_up, uilib.textbuf_line, uilib.text_has_lines, uilib.text_cache_drop, uilib.textbuf_clear, uilib.text_use; building: the protocol
%overlay 5, build

nk_platform {
    %option ignore_unused

    ; the server's target for programs of this machine
    const uword TARGET = "cx16p8c"
    ; the character set, for the server: PETSCII (ISO is to come)
    const ubyte CHARSET = 1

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
