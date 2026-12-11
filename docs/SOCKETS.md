# nk and the socket library

What nk needs to know about the `socket` library (github.com/p8ug/prog8socket)
and about testing on a C64 Ultimate.  Collected while the library was
developed (2026-12); the library's own documentation is in its clone (see
`AGENTS.md`): `docs/getting-started.md`, `docs/api.md`, `docs/drivers.md`,
`docs/demos.md`, `docs/overlays.md`, `docs/reu-requirements.md`.

## Using it

```prog8
%import socket_platform         ; picks the driver: UCI on the C64, Calypso on the X16

if not socket.init() {
    txt.print(socket.strerror(socket.errno))
    return
}
defer socket.close_all()        ; on every way out, also sys.exit()
ubyte fd = socket.create(socket.SOCK_STREAM)
if not socket.connect(fd, host, port) ...
void socket.send_all(fd, buffer, size)
```

- `recv(fd, buf, size)` never waits: it returns the number of bytes, 0
  when the peer closed, or `SOCKET_ERROR` with `errno` (`EWOULDBLOCK`: no
  data yet).  `recv_wait()` waits up to `socket.timeout` jiffies;
  `recv_line()` reads a line.
- At most `socket.MAX_RECV` (892) bytes a read and 893 a write on the C64
  Ultimate; `send_all()` splits larger writes.
- `send_string()`, `send_byte()`, `to_ascii()` (PETSCII to ASCII for the
  server), `strerror()`.
- **Socket tracking**: the UCI driver keeps a record of open firmware
  sockets in the cassette buffer, so `socket.init()` closes what an earlier
  run left open (a crash, a RUN/STOP).  With `defer socket.close_all()` a
  program closes them itself.
- **Feature switches** are constants in the library's `socket_features.p8`
  (block `socket_features`, e.g. `TRACK_SOCKETS`).  To change one, put a
  copy of the whole file, with every constant, in this project's `src/`:
  `p8lib srcdirs -own` puts `src/` before the library, so the copy wins.

## The C64 Ultimate's firmware (1.2.1)

- **An empty read takes about 40 ms.**  Loops that wait for data must use
  the jiffy clock (`cbm.RDTIM16()`), never a count of reads; `nk.p8` does.
- No listening sockets (`listen()` fails with `EOPNOTSUPP`): the C64 can
  only connect out.
- The firmware reuses handles and closes a handle itself when the peer
  closes; the library handles both.
- The C64U here is on **WiFi**: TCP stalls for 1.2-1.9 s about once or
  twice a minute.  Timeouts must be several seconds, not one.
- A new connection is slow for its first second or two.

Throughput (nettest, 32 KB): at 1 MHz about 32 KB/s down and 40 KB/s up;
at 64 MHz about 245-270 KB/s down and 390 KB/s up.

## Memory: overlays and the REU (p8p8, C64)

A tool with uilib and nk may not fit in main memory.  Measured with the
socket library (see its `docs/overlays.md`):

- `socket` and `socket_uci_hw` together are about 5.2 KB of code, about
  1200 bytes too much for one overlay (`$c000-$cfe0`).
- `%overlay 1, socket_uci_hw` (the hardware layer in an overlay) costs no
  measurable speed and saves about 2 KB of main memory.
- `socket` and `socket_uci_hw` in two different overlays cost up to a third
  of the throughput (nearly every call goes from one to the other).
- Every call from main memory into an overlay other than the one in the
  window costs two fetches (the window is restored after the call): keep
  what the main program calls often in one overlay.
- A program with overlays reads `name.non` from the device it was loaded
  from at its first overlay call: about 320 bytes a second from the C64U's
  emulated 1541, so make the first call early, behind a message.

p8p8's `xmem` / `xstream` (regions of the REU by name, streams over 64 KB)
work with the library on the C64U, at 1 and 64 MHz, also next to overlays
(the socket library's `demo/xmemtest.p8`).  An IDE could keep the project's
sources in the REU and send them from there: `xstream.read()` into a buffer
in main memory, then `socket.send_all()`.  Appending each received piece to
an `xstream` costs nothing measurable at 64 MHz, about 6% at 1 MHz.  See
`~/.local/share/doc/p8p8/lib/docs/xmem.md`.

## Files and devices

- `nk_platform.p8` (C64) sets `diskio.drivenumber` from `$BA`, the device
  the program was loaded from.  A program uploaded with the REST API's
  `run_prg` has `$BA` = 8.
- The user saw a problem reading a file (a font) from the Ultimate's
  software IEC device (#11) where the emulated drive (#8) worked; not
  investigated yet, possibly on p8p8's side.

## Testing on a C64 Ultimate

The socket repository's `tools/` has the scripts (in its p8lib clone, or
`../libnet_uci`, its working copy): `c64u_nettest.sh` (start a server, upload
and run a program, mount a disk image with its overlays), `c64screen.py`
(the C64's screen as text, read over REST), `nettestd.py` (a test server).

- The REST API (`C64U_HOST`, here 192.168.70.80):
  - run a program: `curl -X POST --data-binary @build/nkc64.prg http://$C64U_HOST/v1/runners:run_prg`
  - mount a disk image on drive A (device 8):
    `curl -X POST --data-binary @disk.d64 "http://$C64U_HOST/v1/drives/a:mount?type=d64&mode=readonly"`,
    then wait about 3 s before running.  `c1541` makes the image.
  - turbo: `PUT /v1/configs/U64%20Specific%20Settings/Turbo%20Control?value=Off|Manual`
    and `.../CPU%20Speed?value=64` (values under 10 are space-padded:
    `value=%208`).
- The C64U normally runs at Manual / 64 MHz.  Change it freely for a test,
  and put it back as found.  After `run_prg` the program runs at 1 MHz for
  about 2.4 s before turbo takes effect.
- The C64U is set to NTSC (60 Hz jiffies).
- The first run of a Python server makes macOS ask whether it may accept
  connections; until that is answered the C64's connections stall.
- nk itself was ported to the new library and has been run on hardware
  against `prog8nkd` on another machine (not a local server).

## The Commander X16 (Calypso)

nk runs on an X16 with a Calypso (192.168.70.81 here) since 2026-12-10,
with the library at `d2c5fb8` and the patched firmware (the library's
`docs/calypso.md`).

- `caly run --hard build/nkcx16.prg` runs a program; `caly upload FILE`
  puts a file on the SD card (the program's `.non` file and `nk.conf` have
  to be there).  A newer caly (kept as `caly.new` here) stopped with
  an error of its own on `download` for every file that was there
  (2026-12-10); `caly` is the older one, which fetches them.
- `net.bin` is loaded at $a000 into the RAM bank
  `socket_calypso_hw.netbank` and called there through `JSRFAR`, whatever
  bank is chosen (library `187e78d`), so `socket` can be in an overlay
  (nk has it with `build`); `socket_calypso_hw`, which chooses the bank
  to load, stays in main memory.  Left at 0 the library takes the top
  bank, which is where xmem puts kept regions, and nk uses xmem (the
  built files): `nk_platform.net_setup()` reserves two banks of xmem's
  ("nk_net", a region for this run) and gives the first whole bank in
  them as `netbank`.  The overlays are in the banks from 1.
- `src/socket_features.p8` is nk's copy of the library's switches with
  `UDP = false` (`d2c5fb8`): nk uses TCP only, and without UDP the X16's
  driver has no datagram buffer, 1.7 KB of main memory.
- Four sockets: the build's and the control agent's at once work.
- `make test-agent-x16` types a program, saves it and builds it there.
