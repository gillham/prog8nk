; Network Kompile: an editor with a menu bar, a build log and the
; project's settings, which sends the sources to a compile server (nkd)
; and gets the program back.
;
; The editor is uilib_edit, with uilib's menus, dialogs and log.  Build
; saves the text, sends it (and the other files of nk.conf) to the server,
; shows what the toolchain says as it comes, and writes the files that come
; back to the disk.  The protocol is version 2: PROTOCOL.md of the server's
; repository (prog8nkd).
;
; The keys: C= and a menu's letter opens that menu (C=-F File, C=-E
; Edit, C=-P Project, C=-B Build, C=-T Options; on the X16 C= is Alt),
; and CTRL and a letter is a command: CTRL-O opens a file, CTRL-S saves,
; CTRL-Z undoes, CTRL-F finds, CTRL-G finds the next, CTRL-L goes to a
; line, CTRL-B builds, CTRL-R builds and runs the program (nk ends),
; CTRL-Q quits, and so does STOP, which asks first.  C= with cursor up or down moves a page
; (and the X16's Page up and Page down).
; F2 lists the project's files to go to one, F3 saves, F5 builds, F6
; goes to the next error of the build, F7 shows the log, F1 shows the
; keys (the block help), F8 opens the menus too, and closes them
; (as C= and the open menu's letter does).  The cursor's line and column are at the right end of the
; editor's top line.
;
; On the C64 the program has overlays and needs an REU (the list of
; overlays, the font and the text's page store are in
; src/c64/nk_platform.p8).
%import textio
%import strings
%import conv
%import diskio
%import uilib
%import uilib_menu
%import uilib_dialog
%import uilib_status
%import uilib_text
%import uilib_files
%import uilib_edit
%import socket_platform
%import xstream
%import nk_features
%import nk_agent
%import nk_platform

main {
    const ubyte CMD_NEW = 1
    const ubyte CMD_OPEN = 2
    const ubyte CMD_SAVE = 3
    const ubyte CMD_SAVE_AS = 4
    const ubyte CMD_DRIVE = 5
    const ubyte CMD_QUIT = 6
    const ubyte CMD_BUILD = 7
    const ubyte CMD_LOG = 8
    const ubyte CMD_CONNECT = 9
    const ubyte CMD_SETTINGS = 10
    const ubyte CMD_ABOUT = 11
    const ubyte CMD_MENU = 12
    const ubyte CMD_UNDO = 13
    const ubyte CMD_FIND = 14
    const ubyte CMD_FIND_NEXT = 15
    const ubyte CMD_GOTO = 16
    const ubyte CMD_NEXT_ERROR = 17
    const ubyte CMD_RUN = 18
    const ubyte CMD_PROJECT = 19
    const ubyte CMD_PROJECT_ADD = 20
    const ubyte CMD_PROJECT_REMOVE = 21
    const ubyte CMD_HELP = 22

    uilib.MenuItem[9] file_items = [
        ["&New", CMD_NEW, 0],
        ["&Open...", CMD_OPEN, 0],
        ["&Save", CMD_SAVE, 0],
        ["Save &as...", CMD_SAVE_AS, 0],
        ["&Drive...", CMD_DRIVE, 0],
        [uilib.NULL, 0, 0],
        ["&Help  f1", CMD_HELP, 0],
        ["A&bout", CMD_ABOUT, 0],
        ["&Quit", CMD_QUIT, 0]
    ]
    uilib.MenuItem[5] edit_items = [
        ["&Undo", CMD_UNDO, 0],
        [uilib.NULL, 0, 0],
        ["&Find...", CMD_FIND, 0],
        ["Find &next", CMD_FIND_NEXT, 0],
        ["&Go to line...", CMD_GOTO, 0]
    ]
    uilib.MenuItem[3] project_items = [
        ["&Files...  f2", CMD_PROJECT, 0],
        ["&Add this file", CMD_PROJECT_ADD, 0],
        ["&Remove this file", CMD_PROJECT_REMOVE, 0]
    ]
    uilib.MenuItem[6] build_items = [
        ["&Build", CMD_BUILD, 0],
        ["&Run", CMD_RUN, 0],
        ["Next &error  f6", CMD_NEXT_ERROR, 0],
        ["&Log", CMD_LOG, 0],
        [uilib.NULL, 0, 0],
        ["&Test connection", CMD_CONNECT, 0]
    ]
    uilib.MenuItem[1] options_items = [
        ["&Settings...", CMD_SETTINGS, 0]
    ]
    uilib.Menu[5] menus = [
        ["&File", &&file_items[0], len(file_items), 0],
        ["&Edit", &&edit_items[0], len(edit_items), 0],
        ["&Project", &&project_items[0], len(project_items), 0],
        ["&Build", &&build_items[0], len(build_items), 0],
        ["Op&tions", &&options_items[0], len(options_items), 0]
    ]

    ; (the platform sets the theme, for a font with box lines of its own)
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]

    uilib.StatusItem[4] status_items = [
        ["F2 Files", uilib.KEY_F2, CMD_PROJECT],
        ["F3 Save", uilib.KEY_F3, CMD_SAVE],
        ["F5 Build", uilib.KEY_F5, CMD_BUILD],
        ["F7 Log", uilib.KEY_F7, CMD_LOG]
    ]
    uilib.StatusLine status_line = [&&status_items[0], len(status_items), 0, &&style]

    ; the X16's keys for a page (the KERNAL's codes)
    const ubyte KEY_PAGE_UP = $82
    const ubyte KEY_PAGE_DOWN = $02

    str help_title = "Keys"         ; (in main memory: uilib draws it)

    ; the commands' keys: CTRL and a letter.  (C= and a letter is a menu:
    ; the two do not share a modifier, so they may share a letter.)
    uilib.KeyCommand[9] key_commands = [
        ['o', uilib.MOD_CTRL, CMD_OPEN],
        ['s', uilib.MOD_CTRL, CMD_SAVE],
        ['q', uilib.MOD_CTRL, CMD_QUIT],
        ['z', uilib.MOD_CTRL, CMD_UNDO],
        ['f', uilib.MOD_CTRL, CMD_FIND],
        ['g', uilib.MOD_CTRL, CMD_FIND_NEXT],
        ['l', uilib.MOD_CTRL, CMD_GOTO],
        ['b', uilib.MOD_CTRL, CMD_BUILD],
        ['r', uilib.MOD_CTRL, CMD_RUN]
    ]

    ; the text's file name; empty for a new text
    str name = "?" * 16
    str save_error = "?" * 64
    uilib.EditView view = [name, 0, 1, 0, 0]

    ; the build log: in extended memory where the build has it
    const uword LOG_SIZE = 1024
    const uword XLOG_SIZE = 16384
    uilib.TextBuffer log = [memory("nk_log", if uilib.XMEM 1 else LOG_SIZE, 1), LOG_SIZE, 0, 0]
    uilib.TextView log_view = [&&log, "Log", 0, 1, 0, 0]

    ; the settings, as nk.conf has them (config)
    str host = "?" * 39
    str port = "?" * 5
    str client = "?" * 15
    str target = "?" * 15
    str main_file = "?" * 16
    ; the text that was open at the last Run, and the cursor's line: nk
    ; opens it when it starts
    str open_file = "?" * 16
    str open_line = "?" * 5

    str text = "?" * 79             ; for messages and log lines

    ; one buffer for nk.conf and for the records of a build: a record's
    ; three bytes, its payload and a 0 after it
    const uword IO_SIZE = 3 + 512 + 1
    uword io = memory("nk_io", IO_SIZE, 1)

    sub start() {
        uilib.init()
        defer uilib.done()
        ; (ISO on the Commander X16 has both cases as it is)
        if not uilib.ISO
            txt.lowercase()
        void uilib.textbuf_open(&&log, "nk_log", XLOG_SIZE)
        build.setup()
        nk_platform.text_setup()
        bool ready = uilib.edit_init(sys.progend(), nk_platform.text_top())
        if uilib.XMEM and not xmem.require()
            ready = false
        if not ready {
            txt.print("no memory for the text\npress a key")
            void uilib.getkey()
            return
        }
        nk_platform.screen_start()
        defer nk_platform.screen_stop()
        defer build.done()

        name[0] = 0
        uilib.textbuf_clear(&&log)
        view.width = uilib.screen_width
        view.height = uilib.screen_height - 3
        log_view.width = uilib.screen_width
        log_view.height = uilib.screen_height - 3
        status_line.row = uilib.screen_height - 1
        txt.cls()
        uilib.menubar_draw(&&bar)
        uilib.statusline_draw(&&status_line)
        uilib.menu_set_shortcuts(&&key_commands[0], len(key_commands))
        uilib.edit_on_move = &search.show_position
        uilib.menu_close_key = uilib.KEY_F8     ; the key that opens the menus closes them

        config.defaults()
        if config.load()
            message("nk.conf read")
        else
            message("no nk.conf: see options, settings")
        if nk_features.AGENT
            agent.start()
        if nk_features.AUTOSTART
            autostart()
        else if open_file[0] != 0
            reopen()

        repeat {
            ubyte key = uilib.edit_run(&&view, &&style)
            ubyte command = uilib.statusline_command(&&status_line, key)
            if command == 0
                command = uilib.key_command(&&key_commands[0], len(key_commands), key)
            if key == uilib.KEY_ESCAPE {
                ; STOP (ESC) asks first: one STOP too many, after those
                ; that closed a menu, must not end nk.  (A changed text
                ; has its own question, in CMD_QUIT.)  STOP again, or
                ; Return, stays.
                if not uilib_store.modified and uilib.msg_box("Quit", "Leave nk?", "&Stay|&Quit", &&style) != 1
                    continue
                command = CMD_QUIT
            }
            ; (shift and F5 on the C64: not a key command, which would
            ; want to know of the shift)
            if key == uilib.KEY_F6
                command = CMD_NEXT_ERROR
            if key == uilib.KEY_F1
                command = CMD_HELP
            ; (a key without a modifier for the menus: the agent's scripts
            ; use it, which cannot hold C= on the X16)
            if key == uilib.KEY_F8
                command = CMD_MENU
            ; C= (Alt) with cursor up or down: a page.  (Not CTRL: with
            ; it, cursor down is the code of CTRL-Q.)  And the X16's
            ; Page up and Page down keys.
            if uilib.key_mods & uilib.MOD_COMMAND == uilib.MOD_CBM {
                if key == uilib.KEY_UP {
                    search.page(false)
                    continue
                }
                if key == uilib.KEY_DOWN {
                    search.page(true)
                    continue
                }
            } else if not uilib.is_command_key() {
                if key == KEY_PAGE_UP {
                    search.page(false)
                    continue
                }
                if key == KEY_PAGE_DOWN {
                    search.page(true)
                    continue
                }
            }
            if command == 0 {
                ; C= and a menu's hotkey
                ubyte index = uilib.menubar_find(&&bar, key)
                if index != 255
                    command = uilib.menubar_run(&&bar, index)
            }
            if command == CMD_MENU
                command = uilib.menubar_run(&&bar, 0)
            when command {
                CMD_NEW -> files.new()
                CMD_OPEN -> files.open()
                CMD_SAVE -> void files.save()
                CMD_SAVE_AS -> void files.save_as()
                CMD_DRIVE -> files.drive()
                CMD_UNDO -> {
                    if not uilib.edit_undo()
                        message("nothing to undo")
                }
                CMD_FIND -> search.find_ask()
                CMD_FIND_NEXT -> search.find()
                CMD_GOTO -> search.go_to()
                CMD_NEXT_ERROR -> search.next_error()
                CMD_PROJECT -> project.choose()
                CMD_PROJECT_ADD -> project.add_this()
                CMD_PROJECT_REMOVE -> project.remove_this()
                CMD_BUILD -> build.run()
                CMD_RUN -> build.run_program()
                CMD_CONNECT -> build.test()
                CMD_LOG -> show_log()
                CMD_SETTINGS -> config.edit()
                CMD_HELP -> help.show()
                CMD_ABOUT -> void uilib.msg_box("About", "network kompile\nedit here,\ncompile there", "&Ok", &&style)
                CMD_QUIT -> {
                    if files.may_lose()
                        break
                }
            }
        }
        ; (not a defer: that would stay in a program without the agent)
        if nk_features.AGENT
            agent.stop()
        txt.cls()
    }

    ; a test's way in (nk_features.AUTOSTART): the main file of nk.conf is
    ; opened and built, with no key pressed
    sub autostart() {
        if main_file[0] == 0
            return
        void strings.copy(main_file, name)
        if uilib.edit_load(name)
            build.run()
        else {
            name[0] = 0
            message("autostart: the main file could not be read")
        }
    }

    ; the text of the last Run, where the cursor was
    sub reopen() {
        void strings.copy(open_file, name)
        if uilib.edit_load(name) {
            void uilib.edit_goto(conv.str2uword(open_line), 1)
            message(name)
        } else
            name[0] = 0
    }

    ; Run: nk ends here, and the program of the disk is started.  nk.conf
    ; gets the text's name and line, for nk's next start.
    sub launch(str program) {
        void strings.copy(name, open_file)
        void strings.copy(conv.str_uw(uilib.edit_line()), open_line)
        void config.save()
        if nk_features.AGENT
            agent.stop()
        build.done()
        uilib.done()
        nk_platform.screen_stop()
        nk_platform.launch(program, uilib.current_drive)
    }

    ; the server's host as the network wants it, in build.ascii_host
    sub host_to_ascii() {
        if uilib.ISO
            void strings.copy(host, build.ascii_host)
        else
            socket.to_ascii(host, build.ascii_host)
    }

    ; the log, with its last lines
    sub show_log() {
        uilib.textview_run(&&log_view, &&style, true)
    }

    ; the message row, above the status line
    sub message(str line) {
        uilib.draw_text(0, uilib.screen_height - 2, line, uilib.screen_width, uilib.text_color, false)
    }

    ; a line for the log, of one or two parts (NULL for none)
    sub log_line(str first, str second) {
        uilib.textbuf_add(&&log, first)
        if second != uilib.NULL
            uilib.textbuf_add(&&log, second)
        uilib.textbuf_line(&&log, "")
    }
}

; the file commands (their data is in main)
files {
    sub new() {
        if may_lose() {
            project.remember()
            uilib.edit_new()
            main.name[0] = 0
            main.message("new text")
        }
    }

    sub open() {
        ubyte height = min(uilib.screen_height - 6, 18)
        uword file = uilib.file_pick("Open", uilib.NULL, &&main.style, uilib.screen_width / 2 - 10, 2, 20, height)
        if file != uilib.NULL
            void load(file)
    }

    ; another file in place of the text (which is saved first if that is
    ; wanted), with the cursor where it was when the file is one of the
    ; project.  True when it is the text now; it is at once when it was
    ; the text already.
    sub load(str file) -> bool {
        if strings.compare(file, main.name) == 0
            return true
        if not may_lose()
            return false
        project.remember()
        void strings.ncopy(file, main.name, len(main.name))
        main.message("reading...")
        if not uilib.edit_load(main.name) {
            main.name[0] = 0
            void uilib.msg_box("Open", "the file could\nnot be read", "&Ok", &&main.style)
            main.message("")
            return false
        }
        project.restore()
        if uilib.edit_cut
            main.message("too long: the end is left out")
        else
            main.message(main.name)
        return true
    }

    sub save() -> bool {
        if main.name[0] == 0
            return save_as()
        main.message("saving...")
        if not uilib.edit_save(main.name) {
            ; with the drive's own message, which says why
            void strings.copy("not saved:\n", main.save_error)
            void strings.append(main.save_error, uilib.file_error())
            void uilib.msg_box("Save", main.save_error, "&Ok", &&main.style)
            main.message("not saved")
            return false
        }
        main.message("saved")
        return true
    }

    sub save_as() -> bool {
        if not uilib.file_save("Save as", main.name, len(main.name) + 1, uilib.NULL, &&main.style) {
            main.message("not saved")
            return false
        }
        return save()
    }

    ; the drive for the files and nk.conf
    sub drive() {
        if uilib.drive_choose(&&main.style) {
            void strings.copy("drive ", main.text)
            void strings.append(main.text, conv.str_ub(uilib.current_drive))
            main.message(main.text)
        }
    }

    ; true if the text may be replaced: it was not changed, or it was saved,
    ; or the changes are not wanted
    sub may_lose() -> bool {
        if not uilib_store.modified
            return true
        when uilib.ask_save_changes(if main.name[0] != 0 main.name else "the text", &&main.style) {
            uilib.ANSWER_SAVE -> return save()
            uilib.ANSWER_DISCARD -> return true
        }
        return false
    }
}

; F1: the keys, in a window, until a key.  The text is in the overlay
; with this code (overlay_data), so it takes none of the main memory:
; each line is copied to main.text for uilib, which is not in this
; overlay, to draw.
help {
    %option overlay_data
    const ubyte WIDTH = 36
    const ubyte LINES = 10
    const ubyte HEIGHT = LINES + 2

    str menus_cbm = "c= f e p b t   opens a menu"
    str menus_alt = "alt f e p b t  opens a menu"
    str page_cbm = "c= up, c= down      a page"
    str page_alt = "alt up, alt down    a page"
    str keys = "ctrl-o open       ctrl-s save\nctrl-f find       ctrl-g next\nctrl-l go to line ctrl-z undo\nctrl-b build      ctrl-r run\nctrl-q quit       stop asks\n\nf2 files  f3 save  f5 build\nf6 next error      f7 log"

    ubyte row

    sub show() {
        ubyte col = (uilib.screen_width - WIDTH) / 2
        row = (uilib.screen_height - HEIGHT) / 2
        uilib.dialog_window.theme = main.style.theme
        uilib.dialog_window.color = main.style.color
        uilib.dialog_window.shadow = main.style.shadow
        uilib.dialog_title.text = main.help_title
        uilib.dialog_title.color = main.style.color
        uilib.dialog_window.title = &&uilib.dialog_title
        uilib.dialog_window.start_col = col
        uilib.dialog_window.start_row = row
        uilib.dialog_window.width = WIDTH
        uilib.dialog_window.height = HEIGHT
        bool saved = uilib.save_rect(col, row, WIDTH + 1, HEIGHT + 1)
        uilib.window(&&uilib.dialog_window)

        bool alt = sys.target == 16
        line(if alt menus_alt else menus_cbm)
        ; the others: one after the other, to each "\n"
        uword at = &keys
        repeat {
            line(at)
            while @(at) != 0 and @(at) != '\n'
                at++
            if @(at) == 0
                break
            at++
        }
        line(if alt page_alt else page_cbm)

        void uilib.getkey()
        if saved
            uilib.restore_rect()
    }

    ; a line of the text, up to its end or its "\n", into the window
    sub line(uword from) {
        ubyte i = 0
        while i < len(main.text) - 1 and from[i] != 0 and from[i] != '\n' {
            main.text[i] = from[i]
            i++
        }
        main.text[i] = 0
        row++
        uilib.draw_text(uilib.dialog_window.start_col + 2, row, main.text, WIDTH - 4, main.style.color, false)
    }
}

; the settings: nk.conf, lines of key=value in the machine's own text
; encoding (the editor can change it too), and the dialog that edits them
config {
    str file = "nk.conf"
    const uword SIZE = 512          ; (of main.io)

    ; (the project's files are lines of their own: file=name, one each;
    ; extra=name, of nk before it had projects, is one too)
    uword[7] @nosplit keys = ["host", "port", "client", "target", "main", "open", "line"]
    uword[7] @nosplit values = [main.host, main.port, main.client, main.target, main.main_file, main.open_file, main.open_line]
    ubyte[7] sizes = [len(main.host), len(main.port), len(main.client), len(main.target), len(main.main_file), len(main.open_file), len(main.open_line)]

    const ubyte WIDTH = 38
    const ubyte HEIGHT = 14
    uilib.Control[12] controls = [
        [uilib.ControlKind::label, "&Host:", 2, 1, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 10, 1, 26, 0, &main.host, len(main.host) + 1, 0],
        [uilib.ControlKind::label, "&Port:", 2, 3, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 10, 3, 6, 0, &main.port, len(main.port) + 1, 0],
        [uilib.ControlKind::label, "C&lient:", 2, 5, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 10, 5, 16, 0, &main.client, len(main.client) + 1, 0],
        [uilib.ControlKind::label, "&Target:", 2, 7, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 10, 7, 16, 0, &main.target, len(main.target) + 1, 0],
        [uilib.ControlKind::label, "&Main:", 2, 9, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 10, 9, 17, 0, &main.main_file, len(main.main_file) + 1, 0],
        [uilib.ControlKind::button, "&Ok", 2, 11, 0, 0, uilib.NULL, 0, 1],
        [uilib.ControlKind::button, "&Cancel", 9, 11, 0, 0, uilib.NULL, 0, 0]
    ]
    uilib.Dialog dialog = ["Settings", &&controls[0], len(controls), 0, 0, WIDTH, HEIGHT, 1]

    sub defaults() {
        main.host[0] = 0
        void strings.copy("8056", main.port)
        void strings.copy("nk", main.client)
        void strings.copy(nk_platform.TARGET, main.target)
        main.main_file[0] = 0
        main.open_file[0] = 0
        main.open_line[0] = 0
        project.clear()
    }

    ; reads nk.conf from the current drive; false when it is not there
    sub load() -> bool {
        if not diskio.f_open(file)
            return false
        uword buffer = main.io
        uword count = diskio.f_read(buffer, SIZE - 1)
        diskio.f_close()
        buffer[count] = 0
        uword pos = 0
        while buffer[pos] != 0 {
            uword line = buffer + pos
            while buffer[pos] != 0 and buffer[pos] != $0d and buffer[pos] != $0a
                pos++
            if buffer[pos] != 0 {
                buffer[pos] = 0
                pos++
            }
            set(line)
        }
        return true
    }

    ; one line of nk.conf: key=value.  Other lines are left out.
    sub set(uword line) {
        ubyte equals
        bool found
        equals, found = strings.find(line, '=')
        if not found
            return
        line[equals] = 0
        ubyte i
        for i in 0 to len(keys) - 1 {
            if strings.compare(line, keys[i]) == 0
                void strings.ncopy(line + equals + 1, values[i], sizes[i])
        }
        if strings.compare(line, "file") == 0 or strings.compare(line, "extra") == 0
            void project.add(line + equals + 1)
    }

    ; writes nk.conf to the current drive, in place of the one there: a
    ; sequential file, as the editor's texts are (uilib's file routines,
    ; which keep the drive's message for file_error())
    sub save() -> bool {
        uilib.write_file_open(file)
        ubyte i
        for i in 0 to len(keys) - 1 {
            put(keys[i])
            put("=")
            put(values[i])
            put("\n")
        }
        if project.count != 0 {
            for i in 0 to project.count - 1 {
                put("file=")
                put(project.name_of(i))
                put("\n")
            }
        }
        return uilib.write_file_close()
    }

    sub put(str part) {
        uilib.write_file_bytes(part, strings.length(part))
    }

    ; the dialog, in the middle of the screen; Ok writes nk.conf
    sub edit() {
        dialog.col = 0
        if uilib.screen_width > WIDTH
            dialog.col = (uilib.screen_width - WIDTH) / 2
        dialog.row = 2
        if uilib.screen_height > HEIGHT + 4
            dialog.row = (uilib.screen_height - HEIGHT) / 2
        if uilib.dialog_run(&&dialog, &&main.style) == 0 {
            main.message("settings not changed")
            return
        }
        main.message("writing nk.conf...")
        if save()
            main.message("settings saved in nk.conf")
        else {
            void strings.copy("nk.conf not saved:\n", main.save_error)
            void strings.append(main.save_error, uilib.file_error())
            void uilib.msg_box("Settings", main.save_error, "&Ok", &&main.style)
            main.message("settings not saved")
        }
    }
}

; Build: the text and the other files of nk.conf go to the server, its
; lines are shown as they come, and the files it built are kept in
; extended memory until the connection is closed and then written to the
; disk.  The protocol's records: a type, a length (low byte first) and so
; many bytes, of which a sender puts at most 512 in one record.
build {
    const ubyte VERSION = 2
    ; record types (ASCII letters, whatever the program's encoding)
    const ubyte REC_HELLO = $48     ; H
    const ubyte REC_PROJECT = $50   ; P
    const ubyte REC_FILE = $46      ; F
    const ubyte REC_DATA = $44      ; D
    const ubyte REC_BUILD = $42     ; B
    const ubyte REC_LOG = $4c       ; L
    const ubyte REC_ERROR = $45     ; E
    const ubyte REC_OUTPUT = $4f    ; O
    const ubyte REC_END = $5a       ; Z
    const ubyte FILE_TEXT = 1
    const ubyte FILE_MAIN = 2
    const uword PIECE = 512         ; the most bytes of a record's payload
    const ubyte STATUS_OK = 0
    const ubyte STATUS_NONE = 255   ; no end record came

    bool net_ready                  ; socket.init() worked
    ubyte fd
    bool connected
    str ascii_host = "?" * 39
    str project_name = "?" * 16
    uword payload                   ; in main.io, behind the record's three bytes
    ubyte status = STATUS_NONE      ; of the last build
    long sent                       ; bytes of the file that is being sent

    ; the files that came back: in one stream of extended memory, one
    ; after the other
    const long OUT_SIZE = 262144
    const ubyte OUT_MAX = 4
    const ubyte OUT_NAME = 17
    ubyte[xstream.STATE] out
    bool out_ready
    bool out_lost                   ; one did not fit
    ubyte out_count
    ubyte out_current               ; the one data records belong to; 255: none
    uword out_names = memory("nk_outnames", OUT_MAX * OUT_NAME, 1)
    long[OUT_MAX] out_start
    long[OUT_MAX] out_size

    ; the errors with a place: the first ERROR_MAX of a build are kept in
    ; extended memory, ERROR_SIZE bytes each, and one of them is here, in
    ; `error`: the line (2 bytes), the column, the file's name and the
    ; message, each with its 0
    const ubyte ERROR_MAX = 16
    const ubyte ERROR_FILE = 3
    const ubyte ERROR_TEXT = ERROR_FILE + 17
    const ubyte ERROR_SIZE = ERROR_TEXT + 51
    uword error = memory("nk_error", ERROR_SIZE, 1)
    long error_region               ; 0: none, and only the first is kept
    ubyte error_count               ; how many came
    ubyte error_kept
    ubyte error_shown               ; the one that next_error() showed last

    ; the window with the build's lines
    uilib.Title live_title = ["Build", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, 0]
    uilib.Window live_window = [uilib.NULL, &&live_title, 0, 0, uilib.NULL, 0, 1, 0, 0]
    ubyte live_row
    bool live                       ; it is on the screen
    bool live_saved                 ; ... and what was under it is kept
    bool for_run                    ; Run: no key is waited for after a good build

    ; at the program's start, before xmem.require(): room for the files
    sub setup() {
        payload = main.io + 3
        ; (uilib.init() has set up extended memory where it uses it)
        if not uilib.XMEM
            void xmem.init()
        out_ready = xstream.open(&out, "nk_out", OUT_SIZE)
        error_region = xmem.reserve("nk_errors", ERROR_MAX as uword * ERROR_SIZE)
        nk_platform.net_setup()
    }

    sub run() {
        if main.name[0] == 0 or uilib_store.modified {
            if not files.save() {
                main.message("not built: the text is not saved")
                return
            }
        }
        live_open()
        error_count = 0
        error_kept = 0
        out_count = 0
        out_current = 255
        out_lost = false
        status = STATUS_NONE
        xstream.clear(&out)

        bool done = session()
        if connected {
            void socket.close(fd)
            connected = false
        }
        if done and status == STATUS_OK {
            ubyte i
            for i in 0 to out_count - 1 {
                if out_count != 0 and not write_output(i)
                    status = STATUS_NONE
            }
        }
        bool good = status == STATUS_OK and error_count == 0 and not out_lost
        if not nk_features.AUTOSTART and not (for_run and good) {
            say("press a key")
            void uilib.getkey()
        }
        live_close()

        if error_kept != 0 {
            ; the first error: on the message row, and the cursor there
            error_shown = 255
            search.next_error()
        } else if status == STATUS_OK and not out_lost
            main.message("built")
        else
            main.message("not built: see the log (f7)")
    }

    ; Run: builds, and starts the first file that came back
    sub run_program() {
        for_run = true
        run()
        for_run = false
        if status == STATUS_OK and error_count == 0 and not out_lost and out_count != 0
            main.launch(out_names)
    }

    ; the connection's whole course; true when the end record came
    sub session() -> bool {
        say2("build ", main.name)
        if not connect()
            return false
        connected = true

        ; hello: the version, the character set, the client's name
        payload[0] = VERSION
        payload[1] = nk_platform.CHARSET
        void strings.copy(main.client, payload + 2)
        if not send(REC_HELLO, 2 + strings.length(main.client))
            return false

        ; the project (the main file's name without its ending), a 0, the
        ; target
        void strings.copy(if main.main_file[0] != 0 main.main_file else main.name, project_name)
        ubyte dot
        bool found
        dot, found = strings.rfind(project_name, '.')
        if found and dot != 0
            project_name[dot] = 0
        ubyte length = strings.copy(project_name, payload)
        length++
        length += strings.copy(main.target, payload + length)
        if not send(REC_PROJECT, length)
            return false

        ; the files: the text here, the main file if it is another, and the
        ; project's other files
        bool text_is_main = main.main_file[0] == 0 or strings.compare(main.main_file, main.name) == 0
        if not text_is_main {
            if not send_disk(main.main_file, FILE_TEXT | FILE_MAIN)
                return false
        }
        if not send_text(if text_is_main FILE_TEXT | FILE_MAIN else FILE_TEXT)
            return false
        if project.count != 0 {
            ubyte i
            for i in 0 to project.count - 1 {
                uword other = project.names + i * project.ENTRY
                if strings.compare(other, main.name) != 0 and strings.compare(other, main.main_file) != 0 {
                    if not send_disk(other, FILE_TEXT)
                        return false
                }
            }
        }
        if not send(REC_BUILD, 0)
            return false
        say("building...")
        return receive()
    }

    ; a connection to the server of the settings, in fd; false, with the
    ; reason in the log, when there is none
    sub connect() -> bool {
        ; (say2() builds its line in main.text)
        void strings.copy("connecting to ", main.text)
        void strings.append(main.text, main.host)
        void strings.append(main.text, ":")
        void strings.append(main.text, main.port)
        say(main.text)
        if main.host[0] == 0 {
            say("no host: see options, settings")
            return false
        }
        if not net_ready {
            if not socket.init() {
                say2("network: ", socket.strerror(socket.errno))
                return false
            }
            net_ready = true
        }
        fd = socket.create(socket.SOCK_STREAM)
        if fd == socket.INVALID_SOCKET {
            say2("socket: ", socket.strerror(socket.errno))
            return false
        }
        main.host_to_ascii()
        if not socket.connect(fd, ascii_host, conv.str2uword(main.port)) {
            say2("connect: ", socket.strerror(socket.errno))
            void socket.close(fd)
            return false
        }
        return true
    }

    ; sends the record whose payload is at payload
    sub send(ubyte kind, uword length) -> bool {
        main.io[0] = kind
        main.io[1] = lsb(length)
        main.io[2] = msb(length)
        if socket.send_all(fd, main.io, length + 3) == length + 3
            return true
        say2("send: ", socket.strerror(socket.errno))
        return false
    }

    sub send_file_record(str name, ubyte flags) -> bool {
        sent = 0
        payload[0] = flags
        return send(REC_FILE, 1 + strings.copy(name, payload + 1))
    }

    ; the editor's text, under its name
    sub send_text(ubyte flags) -> bool {
        if not send_file_record(main.name, flags)
            return false
        ubyte count = uilib_store.chunks()
        ubyte chunk = 0
        while chunk != count {
            uword bytes
            uword left
            bytes, left = uilib_store.chunk_read(chunk)
            while left != 0 {
                uword piece = min(left, PIECE)
                sys.memcopy(bytes, payload, piece)
                if not send(REC_DATA, piece)
                    return false
                sent += piece
                bytes += piece
                left -= piece
            }
            chunk++
        }
        say_size("sent ", main.name, sent)
        return true
    }

    ; a file of the disk, a piece at a time
    sub send_disk(str name, ubyte flags) -> bool {
        if not send_file_record(name, flags)
            return false
        bool ok = true
        uilib.read_file_open(name)
        do {
            uword piece = uilib.read_file_bytes(payload, PIECE)
            if piece != 0 and not send(REC_DATA, piece) {
                ok = false
                break
            }
            sent += piece
        } until uilib.read_file_status != uilib.READ_MORE
        uilib.read_file_close()
        if ok and uilib.read_file_status == uilib.READ_ERROR {
            say2("could not read ", name)
            ok = false
        }
        if ok
            say_size("sent ", name, sent)
        return ok
    }

    ; the server's records, up to the end record
    sub receive() -> bool {
        socket.timeout = 120 * 60       ; a toolchain may be silent for long
        repeat {
            if socket.recv_all(fd, main.io, 3) != 3
                break
            uword length = mkword(main.io[2], main.io[1])
            if length > PIECE {
                say("a record that is too long")
                return false
            }
            if length != 0 and socket.recv_all(fd, payload, length) != length
                break
            payload[length] = 0
            when main.io[0] {
                REC_LOG -> say(payload)
                REC_ERROR -> {
                    if length > 3 {
                        error_count++
                        if error_kept < ERROR_MAX and (error_region != 0 or error_kept == 0) {
                            error[0] = payload[0]
                            error[1] = payload[1]
                            error[2] = payload[2]
                            void strings.ncopy(payload + 3, error + ERROR_FILE, ERROR_TEXT - ERROR_FILE - 1)
                            void strings.ncopy(payload + 4 + strings.length(payload + 3), error + ERROR_TEXT, ERROR_SIZE - ERROR_TEXT - 1)
                            if error_region != 0
                                xmem.stash(error, error_region + error_kept as uword * ERROR_SIZE, ERROR_SIZE)
                            error_kept++
                        }
                    }
                }
                REC_OUTPUT -> {
                    out_current = 255
                    if length > 4 and out_ready and out_count < OUT_MAX {
                        out_current = out_count
                        out_count++
                        void strings.ncopy(payload + 4, out_names + out_current * OUT_NAME, OUT_NAME - 1)
                        out_start[out_current] = xstream.length(&out)
                        out_size[out_current] = mklong(payload[3], payload[2], payload[1], payload[0])
                        say_size("receiving ", payload + 4, out_size[out_current])
                    } else {
                        out_lost = true
                        say2("no room for ", payload + 4)
                    }
                }
                REC_DATA -> {
                    if out_current != 255 and not xstream.append(&out, payload, length) {
                        say("no room for it in extended memory")
                        out_lost = true
                        out_count--
                        out_current = 255
                    }
                }
                REC_END -> {
                    if length >= 3 {
                        status = payload[0]
                        say(payload + 3)
                    }
                    return true
                }
            }
        }
        if socket.errno == socket.EOK
            say("the server closed the connection")
        else
            say2("receive: ", socket.strerror(socket.errno))
        return false
    }

    ; a file that came back, from extended memory to the disk as a program
    ; file, in place of one of its name
    sub write_output(ubyte index) -> bool {
        uword name = out_names + index * OUT_NAME
        say2("writing ", name)
        if diskio.exists(name)
            diskio.delete(name)
        bool ok = diskio.f_open_w(name)
        long position = out_start[index]
        long left = out_size[index]
        while ok and left > 0 {
            uword piece = PIECE
            if left < PIECE
                piece = lsw(left)
            if xstream.read(&out, position, payload, piece) != piece or not diskio.f_write(payload, piece)
                ok = false
            position += piece
            left -= piece
        }
        diskio.f_close_w()
        if not ok
            say2("not written: ", diskio.status())
        return ok
    }

    ; Build, Test connection: connects to the server and closes again
    sub test() {
        main.message("connecting...")
        if connect() {
            void socket.close(fd)
            main.message("the server answers")
        } else
            main.message("no connection: see the log (f7)")
    }

    ; the window in which the build's lines are shown as they come
    sub live_open() {
        live_window.theme = main.style.theme
        live_window.color = main.style.color
        live_title.color = main.style.color
        live_window.width = uilib.screen_width
        live_window.height = uilib.screen_height - 3
        ; (when there is no room to keep what is under it, the editor
        ; draws its window anew afterwards)
        live_saved = uilib.save_rect(0, 1, live_window.width, live_window.height)
        live = true
        uilib.window(&&live_window)
        live_row = 0
    }

    sub live_close() {
        if live_saved
            uilib.restore_rect()
        live_saved = false
        live = false
    }

    ; a line for the log, and for the window when it is there
    sub say(str line) {
        main.log_line(line, uilib.NULL)
        if not live
            return
        if live_row == live_window.height - 2 {
            uilib.window(&&live_window)
            live_row = 0
        }
        uilib.draw_text(1, 2 + live_row, line, live_window.width - 2, main.style.color, false)
        live_row++
    }

    ; a line with a file's name and its size
    sub say_size(str what, str name, long size) {
        void strings.copy(what, main.text)
        void strings.ncopy(name, &main.text + strings.length(main.text), 20)
        void strings.append(main.text, ", ")
        void strings.append(main.text, conv.str_l(size))
        void strings.append(main.text, " bytes")
        say(main.text)
    }

    sub say2(str first, str second) {
        ubyte length = strings.copy(first, main.text)
        void strings.ncopy(second, &main.text + length, len(main.text) - length)
        say(main.text)
    }

    ; when the program ends: no socket stays open
    sub done() {
        if net_ready
            socket.close_all()
    }
}

; Find, Go to line, the build's errors one after the other, and the
; cursor's position on the menu bar
search {
    str find_text = "\x00" + "?" * (uilib.EDIT_FIND_MAX - 1)
    str line_text = "?" * 5
    uilib.InputField ask_field = [&&find_text, len(find_text) + 1, 0, 0, 0, 0]

    ; (uilib.edit_on_move: the cursor moved, or the editor starts again)
    ; the cursor's line and column, "12:5", at the right end of the
    ; editor's top line (the menu bar has no room for it in 40 columns)
    const ubyte POSITION_WIDTH = 11
    str position = "?" * 12
    sub show_position() {
        uilib.edit_moved = false
        void strings.copy(conv.str_uw(uilib.edit_line()), position)
        void strings.append(position, ":")
        void strings.append(position, conv.str_uw(uilib.edit_col()))
        ubyte length = strings.length(position)
        ubyte col = uilib.screen_width - 1 - POSITION_WIDTH
        ; (the frame's line again where a longer one was)
        ^^uilib.Theme theme = main.style.theme
        if theme == uilib.NULL
            theme = uilib.theme1
        uilib.fill(col, 1, POSITION_WIDTH - length, theme.tl, main.style.color, false)
        uilib.draw_text(col + POSITION_WIDTH - length, 1, position, length, main.style.color, false)
    }

    ; asks for a text on the message row: false for STOP
    sub ask(str prompt, ^^ubyte text, ubyte size) -> bool {
        main.message(prompt)
        ask_field.text = text
        ask_field.size = size
        ask_field.col = strings.length(prompt)
        ask_field.row = uilib.screen_height - 2
        ask_field.width = uilib.screen_width - ask_field.col
        ask_field.color = uilib.text_color
        bool ok = uilib.input_run(&&ask_field)
        main.message("")
        return ok
    }

    ; finds find_text after the cursor, small and capital letters the same
    sub find() {
        if find_text[0] == 0
            find_ask()
        else if not uilib.edit_find(find_text, true, true)
            main.message("not found")
    }

    sub find_ask() {
        if ask("find: ", &&find_text, len(find_text) + 1) and find_text[0] != 0
            find()
    }

    ; a page up or down: the cursor goes as many lines as the window
    ; shows, less one, and keeps its column where the line has it
    sub page(bool down) {
        uword step = main.view.height - 3
        uword line = uilib.edit_line()
        if down
            line += step
        else if line > step
            line -= step
        else
            line = 1
        void uilib.edit_goto(line, uilib.edit_col())
    }

    sub go_to() {
        line_text[0] = 0
        if ask("line: ", &&line_text, len(line_text) + 1) and line_text[0] != 0
            void uilib.edit_goto(conv.str2uword(line_text), 1)
    }

    ; the next error of the last build (after the last one, the first
    ; again): on the message row, as "2/5 name 12: text", and the cursor
    ; there when it is in this text, or in a file of the project, which
    ; is opened then
    sub next_error() {
        if build.error_kept == 0 {
            main.message("no errors")
            return
        }
        build.error_shown++
        if build.error_shown >= build.error_kept
            build.error_shown = 0
        if build.error_region != 0
            xmem.fetch(build.error, build.error_region + build.error_shown as uword * build.ERROR_SIZE, build.ERROR_SIZE)
        uword file = build.error + build.ERROR_FILE
        uword line = mkword(build.error[1], build.error[0])
        ; (a file of the project is opened for it)
        project.open(file)
        void strings.copy(conv.str_ub(build.error_shown + 1), main.text)
        void strings.append(main.text, "/")
        void strings.append(main.text, conv.str_ub(build.error_count))
        void strings.append(main.text, " ")
        bool here = strings.compare(file, main.name) == 0
        if not here {
            void strings.append(main.text, file)
            void strings.append(main.text, " ")
        }
        void strings.append(main.text, conv.str_uw(line))
        void strings.append(main.text, ": ")
        ubyte length = strings.length(main.text)
        void strings.ncopy(build.error + build.ERROR_TEXT, &main.text + length, len(main.text) - length)
        main.message(main.text)
        if here
            void uilib.edit_goto(line, build.error[2])
    }
}

; The project: the files that a build sends besides the text and the main
; file (nk.conf's lines file=name), and where the cursor was in each, to
; go from one to the other.
project {
    const ubyte MAX = 8
    const ubyte ENTRY = 17          ; a name and its 0
    uword names = memory("nk_project", MAX * ENTRY, 1)
    uword[MAX] @nosplit items       ; the names' addresses, for the list
    uword[MAX] lines                ; the cursor's line in each; 0: not known
    ubyte[MAX] columns
    ubyte count
    uilib.ListBox list = [uilib.NULL, 0, "Project", 0, 2, 20, 0]

    sub clear() {
        count = 0
    }

    sub name_of(ubyte index) -> uword {
        return names + index * ENTRY
    }

    ; a file's number in the project; 255: it is not one of them
    sub find(str name) -> ubyte {
        ubyte i = 0
        while i < count {
            if strings.compare(name, name_of(i)) == 0
                return i
            i++
        }
        return 255
    }

    ; false when it is there already, or there is no room
    sub add(str name) -> bool {
        if name[0] == 0 or count == MAX or find(name) != 255
            return false
        void strings.ncopy(name, name_of(count), ENTRY - 1)
        lines[count] = 0
        count++
        return true
    }

    ; (an error's file) the file as the text, if it is one of the project
    sub open(str name) {
        if find(name) != 255
            void files.load(name)
    }

    ; the cursor's place in the text, if it is a file of the project
    sub remember() {
        ubyte i = find(main.name)
        if i != 255 {
            lines[i] = uilib.edit_line()
            columns[i] = lsb(uilib.edit_col())
        }
    }

    ; ... and the cursor there again, when the file was read
    sub restore() {
        ubyte i = find(main.name)
        if i != 255 and lines[i] != 0
            void uilib.edit_goto(lines[i], columns[i])
    }

    ; the list of the files: Return opens one
    sub choose() {
        if count == 0 {
            main.message("no files: see project, add this file")
            return
        }
        ubyte i
        for i in 0 to count - 1
            items[i] = name_of(i)
        list.items = &&items
        list.count = count
        list.col = uilib.screen_width / 2 - 10
        list.height = count + 2
        i = find(main.name)
        if i == 255
            i = 0
        i = uilib.list_run(&&list, &&main.style, i)
        if i != 255
            void files.load(name_of(i))
    }

    sub add_this() {
        if main.name[0] == 0
            main.message("save the text first")
        else if add(main.name)
            saved("added to the project")
        else
            main.message("not added: it is there, or 8 are")
    }

    sub remove_this() {
        ubyte i = find(main.name)
        if i == 255 {
            main.message("not a file of the project")
            return
        }
        count--
        while i < count {
            void strings.copy(name_of(i + 1), name_of(i))
            lines[i] = lines[i + 1]
            columns[i] = columns[i + 1]
            i++
        }
        saved("removed from the project")
    }

    ; nk.conf with the project as it is now
    sub saved(str what) {
        main.message("writing nk.conf...")
        if config.save()
            main.message(what)
        else
            main.message("nk.conf could not be written")
    }
}
