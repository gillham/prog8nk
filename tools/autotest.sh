#!/bin/sh
#
# A build on a C64 Ultimate with no key pressed: make test-auto
#
# Starts nkd (the server, from NKD_DIR) on this machine, puts the autostart
# build of nk (build/nkautoc64.prg, which opens the main file of nk.conf
# and builds it when it starts), its overlays, an nk.conf that names this
# machine and test/auto/hello.p8 on a disk image, mounts that on the
# Ultimate's drive A as /USB0/nkauto.d81 and runs the program.  Then it
# waits for the server to say how the build went, fetches the disk and
# compares the program nk wrote there with the server's.
#
# Environment: NKD_DIR (default ../prog8nkd), NK_HOST (this machine's
# address as the C64 sees it; default: that of en0), NK_PORT (8056),
# SOURCE (default test/auto/hello.p8), TIMEOUT (seconds, default 90).
# c64u finds the Ultimate by its config file or C64U_HOST.
#
# Its files are in build/auto (the server's work directory there is
# emptied by the server itself for each build).
#
# Exit status: 0 the program on the disk is the server's, 1 otherwise.
#
NKD_DIR=${NKD_DIR:-../prog8nkd}
NK_HOST=${NK_HOST:-$(ipconfig getifaddr en0 2>/dev/null)}
NK_PORT=${NK_PORT:-8056}
SOURCE=${SOURCE:-test/auto/hello.p8}
TIMEOUT=${TIMEOUT:-90}
OUT=build/auto
DISK=$OUT/nkauto.d81
LOG=$OUT/nkd.log

[ -n "$NK_HOST" ] || { echo "set NK_HOST to this machine's address"; exit 1; }
mkdir -p "$OUT"
: > "$OUT/hello.prg"            # (no program of an earlier run to compare)

# the source and nk.conf as the C64 has them: PETSCII, lines ending in CR
python3 - "$NKD_DIR" "$SOURCE" "$OUT" "$NK_HOST" "$NK_PORT" <<'PY' || exit 1
import sys
sys.path.insert(0, sys.argv[1])
import nkproto
out = sys.argv[3]
conf = f"host={sys.argv[4]}\nport={sys.argv[5]}\nclient=c64u\ntarget=c64p8c\nmain=hello.p8\nextra=\n"
open(out + "/hello.seq", "wb").write(nkproto.to_client(open(sys.argv[2], "rb").read(), nkproto.CHARSET_OSCII))
open(out + "/nk.seq", "wb").write(nkproto.to_client(conf.encode(), nkproto.CHARSET_OSCII))
PY
c1541 -format "nkauto,01" d81 "$DISK" -write build/nkautoc64.prg nk -write build/nkautoc64.non nkautoc64.non \
    -write "$OUT/hello.seq" "hello.p8,s" -write "$OUT/nk.seq" "nk.conf,s" > /dev/null || exit 1

python3 "$NKD_DIR/nkd.py" --port "$NK_PORT" --work "$OUT/work" > "$LOG" 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT INT TERM
sleep 1
kill -0 $SRV 2>/dev/null || { echo "nkd did not start (is one running on port $NK_PORT?):"; cat "$LOG"; exit 1; }

c64u drives unmount a > /dev/null 2>&1
c64u fs upload "$DISK" /USB0/nkauto.d81 > /dev/null || exit 1
c64u drives mount a /USB0/nkauto.d81 --type d81 --mode readwrite > /dev/null || exit 1
sleep 3                         # the drive needs a moment after the mount
c64u runners run-prg-upload build/nkautoc64.prg > /dev/null || exit 1

n=0
until grep -q "built,\|failed (\|refused:\|protocol:\|connection:" "$LOG" || [ $n -ge "$TIMEOUT" ]; do
    sleep 1
    n=$((n + 1))
done
sed 1d "$LOG"
grep -q "built," "$LOG" || { echo "no build within ${TIMEOUT}s, or it failed"; exit 1; }

sleep 5                         # nk writes the program to the disk
c64u drives unmount a > /dev/null 2>&1
c64u fs download /USB0/nkauto.d81 "$OUT/back.d81" > /dev/null || exit 1
c64u drives mount a /USB0/nkauto.d81 --type d81 --mode readwrite > /dev/null
c1541 "$OUT/back.d81" -read hello.prg "$OUT/hello.prg" > /dev/null 2>&1
if cmp -s "$OUT/hello.prg" "$OUT"/work/*/hello.prg; then
    echo "ok: hello.prg on the C64's disk is the server's ($(wc -c < "$OUT/hello.prg" | tr -d ' ') bytes)"
    exit 0
fi
echo "hello.prg on the C64's disk is not the server's"
exit 1
