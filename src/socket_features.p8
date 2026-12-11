; nk's copy of the socket library's switches (at d2c5fb8; it has to have
; every constant of that file), for both machines: without UDP, which nk
; does not use.  The others are the library's.
socket_features {
    %option ignore_unused

    ; UCI (C64/C128): remember the firmware handles of open sockets in the
    ; cassette buffer (socket_platform.TRACK_ADDR), and in init() close the ones
    ; a previous program left open.  The firmware keeps a socket until it is
    ; closed or the machine is reset, and has only about ten: a program that
    ; exits without closing its sockets, run a few times, leaves none (also
    ; not for the Ultimate's own web server and telnet).  Off: programs must
    ; call socket.close() / close_all() on every way out, also RUN/STOP.
    ; Do not use tape I/O with it on.
    const bool TRACK_SOCKETS = true

    ; UCI (C64/C128): let one recv() move up to 1472 bytes (MAX_RECV), the most
    ; the firmware sends for one READ_SOCKET (in two reply blocks).  A UDP
    ; datagram of up to 1472 bytes then arrives whole.  Off: MAX_RECV is 892
    ; (one reply block), a longer datagram is cut off (EMSGSIZE), and the
    ; driver's reply buffer is about 580 bytes smaller.  Buffers that are
    ; passed to recv() with size MAX_RECV must hold MAX_RECV bytes.
    const bool BIG_READS = true

    ; UDP (SOCK_DGRAM sockets).  Off: connect() and bind() of a SOCK_DGRAM
    ; socket fail with EOPNOTSUPP, and the UDP code is left out; on the X16
    ; (Calypso) so is the driver's 1491 byte datagram buffer.  For programs
    ; that use only TCP.
    const bool UDP = false
}
