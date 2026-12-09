; nk's control agent, for tests (nk_features.AGENT): a second connection,
; to a control program on the server's machine (nkctl.py of prog8nkd, on
; the port after nkd's), which types keys into nk and reads its screen.
; The records are those of the build's protocol (a type, a length, the
; payload); "The control agent" in the server's PROTOCOL.md lists them.
;
; uilib waits for a key in a loop that asks the KERNAL (GETIN), and has no
; other way in.  So the agent takes the KERNAL's GETIN vector: there it
; hands out the keys that the control program sent, and between keys it
; looks at its connection.  That runs as part of the main program, not in
; an interrupt, so it may use the network and code in overlays.  While nk
; does not ask for a key (a build, a file being read) the agent does
; nothing; the answer to a row of keys comes when nk asks for the next
; one, so the control program hears when the keys' work is done.
;
; A row of keys has its modifiers (C=, CTRL, shift): the platform puts them
; where uilib reads those of a key from the KERNAL (the C64's SHFLAG; see
; uilib's README, "Keys from a test") for as long as the row's keys last.
%import textio
%import strings
%import conv
%import uilib
%import socket_platform
%import nk_platform

; the part in main memory: the vector, the keys, and when to look
agent_keys {
    %option ignore_unused

    const ubyte MAX = 64
    const ubyte PAUSE = 6           ; jiffies between two looks at the connection
    ; (the agent's constants are here too: in a program without the agent
    ; nothing of the block agent is left, and p8c's output still names a
    ; block for its constants, which the assembler then misses)
    const ubyte VERSION = 2
    ; record types (ASCII letters, whatever the program's encoding)
    const ubyte REC_HELLO = $48     ; H
    const ubyte REC_KEYS = $4b      ; K
    const ubyte REC_SCREEN = $53    ; S
    const ubyte REC_INFO = $49      ; I
    const ubyte REC_QUIT = $51      ; Q
    const ubyte REC_ACK = $41       ; A
    const ubyte PAYLOAD = 100       ; a row of the screen and its number fit
    const uword WAIT = 5 * 60       ; jiffies for the rest of a record

    ubyte[MAX] queue
    ubyte count
    ubyte next
    ubyte mods                      ; of the keys in the queue: uilib's MOD_ bits
    bool held                       ; they are set at the platform
    bool active                     ; connected
    bool busy                       ; inside poll(): GETIN gives nothing
    bool ack_due                    ; the keys' answer is still to send
    ubyte looked                    ; the jiffy clock's low byte at the last look
    uword @shared old_getin

    sub install() {
        if old_getin == 0 {
            old_getin = cbm.IGETIN
            cbm.IGETIN = &hook
        }
    }

    sub remove() {
        if old_getin != 0 {
            cbm.IGETIN = old_getin
            old_getin = 0
        }
    }

    ; the KERNAL's GETIN: a key of the agent's, or what the KERNAL has
    asmsub hook() {
        %asm {{
            jsr  p8b_agent_keys.p8s_step
            cmp  #0
            beq  +
            clc
            rts
+           jmp  (p8b_agent_keys.p8v_old_getin)
        }}
    }

    ; the next key of the control program's, or 0
    sub step() -> ubyte {
        if not active or busy
            return 0
        if next < count
            return take()
        if held {
            nk_platform.key_modifiers(0)
            held = false
        }
        ubyte now = lsb(cbm.RDTIM16())
        if not ack_due and now - looked < PAUSE
            return 0
        looked = now
        busy = true
        agent.poll()
        busy = false
        if next < count
            return take()
        return 0
    }

    ; the queue's next key, with the queue's modifiers held
    sub take() -> ubyte {
        nk_platform.key_modifiers(mods)
        held = true
        next++
        return queue[next - 1]
    }
}

; the part that may be in an overlay: the connection and the commands
agent {
    %option ignore_unused
    ; (here and not in the platforms' lists: a list may only name what is
    ; in the program, and without nk_features.AGENT this block is not)
    %overlay 11

    ubyte fd = 255
    ubyte[3 + agent_keys.PAYLOAD] record

    ; after nk.conf was read: connects to the control program, on the
    ; server's host, at the port after the server's
    sub start() {
        if main.host[0] == 0
            return
        if not build.net_ready {
            nk_platform.net_setup()
            if not socket.init()
                return
            build.net_ready = true
        }
        fd = socket.create(socket.SOCK_STREAM)
        if fd == socket.INVALID_SOCKET
            return
        socket.to_ascii(main.host, build.ascii_host)
        if not socket.connect(fd, build.ascii_host, conv.str2uword(main.port) + 1) {
            drop()
            main.message("agent: no connection")
            return
        }
        record[3] = agent_keys.VERSION
        record[4] = nk_platform.CHARSET
        record[5] = uilib.screen_width
        record[6] = uilib.screen_height
        if send(agent_keys.REC_HELLO, 4) {
            agent_keys.install()
            agent_keys.active = true
            main.message("agent connected")
        }
    }

    sub stop() {
        agent_keys.active = false
        agent_keys.remove()
        if agent_keys.held
            nk_platform.key_modifiers(0)
    }

    ; closes the connection; nk goes on without the agent
    sub drop() {
        agent_keys.active = false
        if fd != socket.INVALID_SOCKET
            void socket.close(fd)
        fd = socket.INVALID_SOCKET
    }

    sub send(ubyte kind, ubyte length) -> bool {
        record[0] = kind
        record[1] = length
        record[2] = 0
        uword size = length
        size += 3
        if socket.send_all(fd, &record, size) == size
            return true
        drop()
        return false
    }

    sub ack(ubyte result) {
        record[3] = result
        void send(agent_keys.REC_ACK, 1)
    }

    ; bytes of a record that has begun to come
    sub rest(uword buffer, uword size) -> bool {
        uword saved = socket.timeout
        socket.timeout = agent_keys.WAIT
        bool whole = socket.recv_all(fd, buffer, size) == size
        socket.timeout = saved
        return whole
    }

    ; nk waits for a key: answers the keys that are used up, or takes the
    ; next record and does what it says
    sub poll() {
        if agent_keys.ack_due {
            agent_keys.ack_due = false
            ack(0)
            return
        }
        uword got = socket.recv(fd, &record, 3)
        if got == socket.SOCKET_ERROR {
            if socket.errno != socket.EWOULDBLOCK
                drop()
            return
        }
        if got == 0 {
            drop()
            return
        }
        if got < 3 and not rest(&record + got, 3 - got) {
            drop()
            return
        }
        ubyte length = record[1]
        if record[2] != 0 or length > agent_keys.PAYLOAD {
            drop()
            return
        }
        if length != 0 and not rest(&record + 3, length) {
            drop()
            return
        }
        when record[0] {
            agent_keys.REC_KEYS -> {
                ; the modifiers, then the keys
                if length == 0 {
                    ack(0)
                    return
                }
                length = min(length - 1, agent_keys.MAX)
                agent_keys.mods = record[3]
                sys.memcopy(&record + 4, &agent_keys.queue, length)
                agent_keys.next = 0
                agent_keys.count = length
                agent_keys.ack_due = true
            }
            agent_keys.REC_SCREEN -> {
                ubyte row
                for row in 0 to uilib.screen_height - 1 {
                    record[3] = row
                    nk_platform.screen_row(row, &record + 4)
                    if not send(agent_keys.REC_SCREEN, uilib.screen_width + 1)
                        return
                }
                ack(0)
            }
            agent_keys.REC_INFO -> {
                record[3] = uilib_store.modified as ubyte
                record[4] = build.status
                record[5] = build.error_count
                void strings.copy(main.name, &record + 6)
                if send(agent_keys.REC_INFO, 3 + strings.length(main.name))
                    ack(0)
            }
            agent_keys.REC_QUIT -> drop()
            else -> ack(1)
        }
    }
}
