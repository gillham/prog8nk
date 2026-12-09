#!/bin/sh
#
# nk driven through its control agent on a C64 Ultimate: make test-agent
#
# Starts nkd (the server) and nkctl (the agent's control program), both
# from NKD_DIR, on this machine; puts the agent build of nk
# (build/nkagentc64.prg), its overlays and an nk.conf that names this
# machine on a disk image, mounts that on the Ultimate's drive A as
# /USB0/nkagent.d81 and runs the program.  nkctl then runs SCRIPT, which
# types a program into nk, saves it as agent.p8 and builds it.  At the end
# the disk is fetched and agent.prg on it compared with the server's.
#
# Environment: NKD_DIR (default ../prog8nkd), NK_HOST (this machine's
# address as the C64 sees it; default: that of en0), NK_PORT (8056; the
# agent uses the port after it), SCRIPT (default test/agent/build.nkctl),
# TIMEOUT (seconds for each step of the script, default 120).
# c64u finds the Ultimate by its config file or C64U_HOST.
#
# Its files are in build/agent.
#
# Exit status: 0 the script held and the program on the disk is the
# server's, 1 otherwise.
#
NKD_DIR=${NKD_DIR:-../prog8nkd}
NK_HOST=${NK_HOST:-$(ipconfig getifaddr en0 2>/dev/null)}
NK_PORT=${NK_PORT:-8056}
SCRIPT=${SCRIPT:-test/agent/build.nkctl}
TIMEOUT=${TIMEOUT:-120}
OUT=build/agent
DISK=$OUT/nkagent.d81
LOG=$OUT/nkd.log

[ -n "$NK_HOST" ] || { echo "set NK_HOST to this machine's address"; exit 1; }
mkdir -p "$OUT"
: > "$OUT/agent.prg"            # (no program of an earlier run to compare)

# nk.conf as the C64 has it: PETSCII, lines ending in CR
python3 - "$NKD_DIR" "$OUT" "$NK_HOST" "$NK_PORT" <<'PY' || exit 1
import sys
sys.path.insert(0, sys.argv[1])
import nkproto
conf = f"host={sys.argv[3]}\nport={sys.argv[4]}\nclient=c64u\ntarget=c64p8c\nmain=\nextra=\n"
open(sys.argv[2] + "/nk.seq", "wb").write(nkproto.to_client(conf.encode(), nkproto.CHARSET_OSCII))
PY
c1541 -format "nkagent,01" d81 "$DISK" -write build/nkagentc64.prg nk -write build/nkagentc64.non nkagentc64.non \
    -write "$OUT/nk.seq" "nk.conf,s" > /dev/null || exit 1

python3 "$NKD_DIR/nkd.py" --port "$NK_PORT" --work "$OUT/work" > "$LOG" 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT INT TERM
sleep 1
kill -0 $SRV 2>/dev/null || { echo "nkd did not start (is one running on port $NK_PORT?):"; cat "$LOG"; exit 1; }

c64u drives unmount a > /dev/null 2>&1
c64u fs upload "$DISK" /USB0/nkagent.d81 > /dev/null || exit 1
c64u drives mount a /USB0/nkagent.d81 --type d81 --mode readwrite > /dev/null || exit 1
sleep 3                         # the drive needs a moment after the mount
c64u runners run-prg-upload build/nkagentc64.prg > /dev/null || exit 1

python3 "$NKD_DIR/nkctl.py" --port $((NK_PORT + 1)) --timeout "$TIMEOUT" "$SCRIPT"
HELD=$?
sed 1d "$LOG"
[ $HELD -eq 0 ] || { echo "the script did not hold"; exit 1; }

sleep 2
c64u drives unmount a > /dev/null 2>&1
c64u fs download /USB0/nkagent.d81 "$OUT/back.d81" > /dev/null || exit 1
c64u drives mount a /USB0/nkagent.d81 --type d81 --mode readwrite > /dev/null
c1541 "$OUT/back.d81" -read agent.prg "$OUT/agent.prg" > /dev/null 2>&1
if cmp -s "$OUT/agent.prg" "$OUT"/work/*/agent.prg; then
    echo "ok: agent.prg on the C64's disk is the server's ($(wc -c < "$OUT/agent.prg" | tr -d ' ') bytes)"
    exit 0
fi
echo "agent.prg on the C64's disk is not the server's"
exit 1
