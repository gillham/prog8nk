#!/bin/sh
#
# nk driven through its control agent, on a C64 Ultimate or on a Commander
# X16 with a Calypso: make test-agent, make test-agent-x16
#
#   tools/agenttest.sh [c64|x16]
#
# Starts nkd (the server) and nkctl (the agent's control program), both
# from NKD_DIR, on this machine, and puts the agent build of nk, its
# overlays and an nk.conf that names this machine where the machine finds
# them:
#   c64   on a disk image, mounted on the Ultimate's drive A as
#         /USB0/nkagent.d81 (c64u finds the Ultimate by its config file or
#         C64U_HOST)
#   x16   on the X16's SD card, with caly
# and runs the program.  nkctl then runs SCRIPTS, which type a program
# into nk, save it as agent.p8 and build it.  At the end agent.prg is
# fetched from the machine and compared with the server's (on the X16
# only when caly can fetch it).
#
# Environment: NKD_DIR (default ../prog8nkd), NK_HOST (this machine's
# address as the other sees it; default: that of en0), NK_PORT (8056; the
# agent uses the port after it), SCRIPTS (default test/agent/build.nkctl,
# and on the C64 test/agent/keys.nkctl after it), TIMEOUT (seconds for
# each step of a script, default 120).
#
# Its files are in build/agent (build/agent-x16).
#
# Exit status: 0 the scripts held and the program on the machine is the
# server's, 1 otherwise.
#
MACHINE=${1:-c64}
NKD_DIR=${NKD_DIR:-../prog8nkd}
NK_HOST=${NK_HOST:-$(ipconfig getifaddr en0 2>/dev/null)}
NK_PORT=${NK_PORT:-8056}
TIMEOUT=${TIMEOUT:-120}
case "$MACHINE" in
c64)
    OUT=build/agent
    PROGRAM=build/nkagentc64
    TARGET=c64p8c
    CHARSET=CHARSET_OSCII
    SCRIPTS=${SCRIPTS:-test/agent/build.nkctl test/agent/keys.nkctl}
    ;;
x16)
    OUT=build/agent-x16
    PROGRAM=build/nkagentcx16
    TARGET=cx16p8c
    # (nk there is built for ISO; CHARSET_PETSCII for one that is not:
    # the Makefile says which)
    CHARSET=${X16_CHARSET:-CHARSET_ASCII}
    SCRIPTS=${SCRIPTS:-test/agent/build.nkctl}
    ;;
*)
    echo "usage: $0 [c64|x16]"
    exit 1
    ;;
esac
DISK=$OUT/nkagent.d81
LOG=$OUT/nkd.log

[ -n "$NK_HOST" ] || { echo "set NK_HOST to this machine's address"; exit 1; }
mkdir -p "$OUT"
: > "$OUT/agent.prg"            # (no program of an earlier run to compare)

# nk.conf in the machine's character set, lines ending in CR
python3 - "$NKD_DIR" "$OUT" "$NK_HOST" "$NK_PORT" "$TARGET" "$CHARSET" <<'PY' || exit 1
import sys
sys.path.insert(0, sys.argv[1])
import nkproto
conf = f"host={sys.argv[3]}\nport={sys.argv[4]}\nclient={sys.argv[5][:-3]}\ntarget={sys.argv[5]}\nmain=\nextra=\n"
open(sys.argv[2] + "/nk.conf", "wb").write(nkproto.to_client(conf.encode(), getattr(nkproto, sys.argv[6])))
PY

python3 "$NKD_DIR/nkd.py" --port "$NK_PORT" --work "$OUT/work" > "$LOG" 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT INT TERM
sleep 1
kill -0 $SRV 2>/dev/null || { echo "nkd did not start (is one running on port $NK_PORT?):"; cat "$LOG"; exit 1; }

if [ "$MACHINE" = c64 ]; then
    c1541 -format "nkagent,01" d81 "$DISK" -write $PROGRAM.prg nk -write $PROGRAM.non nkagentc64.non \
        -write "$OUT/nk.conf" "nk.conf,s" > /dev/null || exit 1
    c64u drives unmount a > /dev/null 2>&1
    c64u fs upload "$DISK" /USB0/nkagent.d81 > /dev/null || exit 1
    c64u drives mount a /USB0/nkagent.d81 --type d81 --mode readwrite > /dev/null || exit 1
    sleep 3                     # the drive needs a moment after the mount
    c64u runners run-prg-upload $PROGRAM.prg > /dev/null || exit 1
else
    caly upload $PROGRAM.non "$OUT/nk.conf" > /dev/null || exit 1
    # (in the background: nkctl has to listen before nk starts, and caly
    # returns when the program runs)
    (sleep 2; caly run --hard $PROGRAM.prg > /dev/null) &
fi

# shellcheck disable=SC2086
python3 "$NKD_DIR/nkctl.py" --port $((NK_PORT + 1)) --timeout "$TIMEOUT" $SCRIPTS
HELD=$?
sed 1d "$LOG"
[ $HELD -eq 0 ] || { echo "the scripts did not hold"; exit 1; }

sleep 2
if [ "$MACHINE" = c64 ]; then
    c64u drives unmount a > /dev/null 2>&1
    c64u fs download /USB0/nkagent.d81 "$OUT/back.d81" > /dev/null || exit 1
    c64u drives mount a /USB0/nkagent.d81 --type d81 --mode readwrite > /dev/null
    c1541 "$OUT/back.d81" -read agent.prg "$OUT/agent.prg" > /dev/null 2>&1
else
    # (a newer caly, caly.new here, stopped with an error of its own for
    # a file that is there: with such a one nk's word for it has to do)
    if ! caly download agent.prg --into "$OUT/" > /dev/null 2>&1; then
        echo "ok, but not compared: the scripts held (nk says it wrote agent.prg), and caly could not fetch it"
        exit 0
    fi
fi
# (the server's newest: its work directory keeps those of other clients)
BUILT=$(ls -t "$OUT"/work/*/agent.prg 2>/dev/null | head -1)
if [ -n "$BUILT" ] && cmp -s "$OUT/agent.prg" "$BUILT"; then
    echo "ok: agent.prg on the $MACHINE is the server's ($(wc -c < "$OUT/agent.prg" | tr -d ' ') bytes)"
    exit 0
fi
echo "agent.prg on the $MACHINE is not the server's"
exit 1
