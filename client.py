import errno, socket, sys, time
s = socket.create_connection((sys.argv[1], 5000))
s.setsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)
s.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPIDLE, 3)
s.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPINTVL, 1)
s.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPCNT, 3)
print("connected", flush=True)
try:
    print("recv returned", s.recv(1), flush=True)
except OSError as e:
    print("recv failed:", errno.errorcode[e.errno], flush=True)
