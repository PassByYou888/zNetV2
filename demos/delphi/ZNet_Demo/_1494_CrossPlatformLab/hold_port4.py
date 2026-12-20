#!/usr/bin/env python3
"""Hold one TCP port on the IPv4 wildcard so the engine's IPv4 bind fails while
IPv6 stays free - the mixed-family case that used to strand a listener."""
import socket
import sys
import time

port = int(sys.argv[1]) if len(sys.argv) > 1 else 22300
secs = int(sys.argv[2]) if len(sys.argv) > 2 else 120

s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("0.0.0.0", port))
s.listen(5)
print("holding 0.0.0.0:%d for %ds" % (port, secs), flush=True)
time.sleep(secs)
