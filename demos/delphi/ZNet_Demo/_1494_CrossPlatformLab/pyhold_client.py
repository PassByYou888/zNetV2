#!/usr/bin/env python3
"""pyhold_client.py - open N TCP connections from a Linux host and hold them.

Why Python instead of cslab: cslab is the FPC library's own load client, which
fits when both ends speak the library's echo. The Delphi Windows server in this
test speaks ZNet console commands, not raw echo, so all the far side needs is
"many sockets that stay open" - a selector loop does that with none of the
build steps.

Two things had to be learned the hard way and are now built in:

* pacing. Firing 100k SYNs in four seconds overflows the server's accept queue
  and the kernel answers the surplus with RST: the first version "finished" in
  4 s with 90087 failures, which looks like a server defect and is not - the
  server was simply accepting at its own rate (a few hundred per second once a
  few tens of thousands are live). --rate keeps the ramp at the rate the server
  can actually consume.
* retries. A burst-shaped RST is a transient, so a failed attempt goes back to
  the queue instead of being counted as a lost connection.

Source addresses are rotated because Linux gives each source address its own
ephemeral port range (28k here), and 8 of them are needed for 100k sockets.

Usage:
  pyhold_client.py HOST PORT COUNT HOLD_SEC [IP_BASE [IP_SPAN [RATE]]]
  pyhold_client.py 192.168.2.134 21990 100000 120 192.168.2.211 8 200
"""
import errno
import selectors
import socket
import sys
import time
import resource
from collections import deque

RETRY_HARD_LIMIT = 2000000


def sources_of(base, span):
    if not base:
        return []
    pre, last = base.rsplit(".", 1)
    return ["%s.%d" % (pre, int(last) + k) for k in range(span)]


def main():
    if len(sys.argv) < 5:
        print(__doc__)
        return 2
    host = sys.argv[1]
    port = int(sys.argv[2])
    target = int(sys.argv[3])
    hold = int(sys.argv[4])
    base = sys.argv[5] if len(sys.argv) > 5 else None
    span = int(sys.argv[6]) if len(sys.argv) > 6 else 1
    rate = int(sys.argv[7]) if len(sys.argv) > 7 else 200
    srcs = sources_of(base, span)

    soft, hard = resource.getrlimit(resource.RLIMIT_NOFILE)
    if soft < target + 4096:
        resource.setrlimit(resource.RLIMIT_NOFILE, (min(hard, target + 4096), hard))
    print("client host=%s port=%d target=%d hold=%ds rate=%d/s sources=%s fd_limit=%d"
          % (host, port, target, hold, rate, ",".join(srcs) if srcs else "<default>",
             resource.getrlimit(resource.RLIMIT_NOFILE)[0]), flush=True)

    sel = selectors.DefaultSelector()
    live = []
    queue = deque(range(target))
    attempts = 0
    failed = 0
    t0 = time.time()
    last_report = t0
    interval = 0.1                    # scheduler tick
    per_tick = max(1, int(rate * interval))

    def close_quietly(s):
        try:
            sel.unregister(s)
        except (KeyError, ValueError):
            pass
        try:
            s.close()
        except OSError:
            pass

    def start_one(idx):
        """Returns 'live', 'pending' or 'retry'."""
        nonlocal failed, attempts
        attempts += 1
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.setblocking(False)
        # small buffers: 100k sockets with the default 2x256 KB would be tens of GB
        s.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 512)
        s.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, 512)
        if srcs:
            try:
                s.bind((srcs[idx % len(srcs)], 0))
            except OSError:
                s.close()
                failed += 1
                return "retry"
        rc = s.connect_ex((host, port))
        if rc == 0:
            live.append(s)
            return "live"
        if rc in (errno.EINPROGRESS, errno.EWOULDBLOCK, errno.EAGAIN):
            sel.register(s, selectors.EVENT_WRITE, None)
            return "pending"
        s.close()
        failed += 1
        return "retry"

    while len(live) < target and time.time() - t0 < 3600:
        # refill: the queue can run dry while the live count is still short,
        # because a rejected attempt is dropped once the retry budget is spent
        if not queue:
            queue.extend(range(target))
        tick = time.time()
        for _ in range(min(per_tick, len(queue))):
            idx = queue.popleft()
            if start_one(idx) == "retry":
                if attempts < RETRY_HARD_LIMIT:
                    queue.append(idx)      # transient RST: try again a bit later
        for key, _ in sel.select(0.01):
            s = key.fileobj
            err = s.getsockopt(socket.SOL_SOCKET, socket.SO_ERROR)
            if err == 0:
                sel.unregister(s)
                live.append(s)
            else:
                close_quietly(s)
                failed += 1
        # Pacing is a wall-clock sleep, not a hope: the selector returns as soon
        # as anything is ready, so without this the loop ran at 20k attempts/s,
        # overflowed the server's accept queue and looked like a server defect.
        spent = time.time() - tick
        if spent < interval:
            time.sleep(interval - spent)
        now = time.time()
        if now - last_report >= 5:
            print("RAMP t=%ds live=%d queued=%d inflight=%d failed_attempts=%d"
                  % (int(now - t0), len(live), len(queue), len(sel.get_map()), failed),
                  flush=True)
            last_report = now

    # drain the in-flight connects
    deadline = time.time() + 120
    while sel.get_map() and time.time() < deadline:
        for key, _ in sel.select(0.2):
            s = key.fileobj
            err = s.getsockopt(socket.SOL_SOCKET, socket.SO_ERROR)
            if err == 0:
                sel.unregister(s)
                live.append(s)
            else:
                close_quietly(s)
                failed += 1

    print("RAMP done t=%ds live=%d failed_attempts=%d"
          % (int(time.time() - t0), len(live), failed), flush=True)

    end = time.time() + hold
    while time.time() < end:
        time.sleep(5)
        for key, _ in sel.select(0):
            close_quietly(key.fileobj)
        print("HOLD t=%ds alive=%d" % (int(time.time() - t0), len(live)), flush=True)

    for s in live:
        close_quietly(s)
    live.clear()
    sel.close()
    print("CLOSED all t=%ds failed_attempts=%d" % (int(time.time() - t0), failed), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
