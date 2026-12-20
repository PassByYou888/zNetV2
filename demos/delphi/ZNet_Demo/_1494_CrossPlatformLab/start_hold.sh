#!/bin/sh
# Start the hold client as root (it needs a 200k fd limit) and leave it running.
# Usage: echo PASS | sudo -S sh start_hold.sh HOST PORT COUNT HOLD IP_BASE SPAN RATE LOG
HOST=${1:-192.168.2.134}
PORT=${2:-21991}
COUNT=${3:-100000}
HOLD=${4:-180}
BASE=${5:-192.168.2.211}
SPAN=${6:-8}
RATE=${7:-150}
LOG=${8:-/tmp/py100k.log}

pkill -f pyhold_client 2>/dev/null
sleep 1
ulimit -n 200000
nohup python3 /home/passbyyou888/pyhold_client.py "$HOST" "$PORT" "$COUNT" "$HOLD" "$BASE" "$SPAN" "$RATE" > "$LOG" 2>&1 &
echo "started pid $! log=$LOG"
