#!/bin/sh
# ===========================================================================
#  soak_linux.sh - repeated connect/close rounds against one echo server, with
#  the server's own file descriptor count sampled after every round.
#
#  Why: fdcycle proves that create -> Listen -> CloseAll -> destroy leaves the
#  fd table flat, but it never accepts a connection. The Windows side of this
#  project needed a soak (many rounds of "start, take traffic, stop") before
#  the leak story was believable, so the POSIX side gets the same treatment:
#  one long-lived server process, N rounds of a short burst of real connections,
#  and /proc/<pid>/fd counted between rounds.
#
#  Expected: the server fd count is identical after every round (it only holds
#  its listener + epoll + eventfds while idle), and the server exits cleanly
#  when asked to stop.
#
#  Usage: ./soak_linux.sh [rounds] [conns] [port] [seconds]
#  Defaults: 10 1000 9500 2
# ===========================================================================
set -u

here=$(cd "$(dirname "$0")" && pwd)
AI=$(cd "$here/.." && pwd)
FPCBIN=$(command -v fpc)
TARGET=$("$FPCBIN" -iTP)-$("$FPCBIN" -iTO)
BIN="$AI/bin/$TARGET/cslab"
LOG="$AI/logs"

ROUNDS=${1:-10}
CONNS=${2:-1000}
PORT=${3:-9500}
SECS=${4:-2}

if [ ! -x "$BIN" ]; then
  echo "[soak] ERROR: $BIN missing, run build_linux.sh first"
  exit 1
fi
mkdir -p "$LOG"
rm -f "$LOG/cslab.stop"

# fdcount PID - open descriptors of another process.
# Linux exposes them as /proc/<pid>/fd. FreeBSD procfs has no fd node, and its
# /dev/fd is a static directory with the 0,1,2 device nodes, so counting that
# returns 3 forever; `fstat -p` is the authoritative source there, and the fd
# column is the fourth field (text/wd/root entries carry a path instead).
fdcount() {
  if [ -d "/proc/$1/fd" ]; then
    ls "/proc/$1/fd" 2>/dev/null | wc -l
  else
    fstat -p "$1" 2>/dev/null | awk '$4 ~ /^[0-9]+$/ { n++ } END { print n + 0 }'
  fi
}

echo "[soak] rounds=$ROUNDS conns=$CONNS port=$PORT seconds=$SECS"
# The server polls for cslab.stop in its own working directory, so it must be
# started from the log directory: launching it from the scripts directory makes
# the stop request invisible and the script fails at the last step (it did).
cd "$LOG" || exit 1
"$BIN" server --port="$PORT" --threads=4 > soak_srv.log 2>&1 &
SRV=$!
cd "$here" || exit 1
sleep 2
if ! kill -0 "$SRV" 2>/dev/null; then
  echo "[soak] FAIL: server died at startup"; tail -5 "$LOG/soak_srv.log"; exit 1
fi

BASE=$(fdcount "$SRV")
echo "[soak] server pid=$SRV idle fds=$BASE"
FIRST=""
FAILROUNDS=0
i=1
while [ "$i" -le "$ROUNDS" ]; do
  "$BIN" client --host=127.0.0.1 --port="$PORT" --conns="$CONNS" \
      --payload=16 --seconds="$SECS" --connect-rate=0 \
      > "$LOG/soak_cli_$i.log" 2>&1
  CLI_RC=$?
  sleep 1
  NOW=$(fdcount "$SRV")
  [ -z "$FIRST" ] && FIRST=$NOW
  DELTA=$((NOW - FIRST))
  [ "$DELTA" -gt 0 ] && FAILROUNDS=$((FAILROUNDS + 1))
  echo "[soak] round $i  client_rc=$CLI_RC  server_fds=$NOW  delta=$DELTA"
  i=$((i + 1))
done

# ask the server to stop the documented way (the cslab.stop handshake file);
# it must be created in the directory the server is watching
: > "$LOG/cslab.stop"
sleep 3
if kill -0 "$SRV" 2>/dev/null; then
  echo "[soak] WARN: server still alive 3 s after stop request, waiting 10 s"
  sleep 10
fi
if kill -0 "$SRV" 2>/dev/null; then
  echo "[soak] FAIL: server did not exit after stop request"
  kill -9 "$SRV" 2>/dev/null
  exit 1
fi
wait "$SRV" 2>/dev/null
TAIL=$(grep -c 'ENGINE stopped' "$LOG/soak_srv.log")
echo "[soak] RESULT rounds=$ROUNDS conns=$CONNS idle_fds=$BASE fds_after_first=$FIRST grow_rounds=$FAILROUNDS engine_stopped_lines=$TAIL"
if [ "$FAILROUNDS" -gt 0 ]; then
  echo "[soak] FAIL: server fd count grew across rounds"
  exit 1
fi
echo "[soak] PASS: server fds flat across $ROUNDS rounds of $CONNS connections"
