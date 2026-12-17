import socket, time
l = socket.socket(); l.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
l.bind(("10.9.0.1", 5000)); l.listen(8)
keep = []
while True: keep.append(l.accept())
