#!/bin/bash
# Root. Usage: e2e.sh DIR   (DIR: before/runsc after/runsc rootfs/ with python3)
# An idle TCP connection with SO_KEEPALIVE (3s idle, 1s interval, 3 probes) is checkpointed and restored by
# runsc with default flags, with the peer alive or unreachable after restore.
D=$(cd "$1" && pwd); H=$(cd "$(dirname "$0")" && pwd); W=$(mktemp -d /tmp/ka-XXXX)
echo "host $(uname -rm) cpu=$(lscpu | sed -n 's/^Model name: *//p' | head -1)"
cp "$H/client.py" "$D/rootfs/client.py"
net() { # a fresh netns with the same addresses
  ip netns del kans 2>/dev/null; ip link del kah 2>/dev/null; ip netns add kans
  ip link add kah address 02:00:00:00:09:01 type veth peer name kac address 02:00:00:00:09:02 netns kans
  ip addr add 10.9.0.1/24 dev kah; ip link set kah up
  ip -n kans addr add 10.9.0.2/24 dev kac; ip -n kans link set kac up; ip -n kans link set lo up
  ip -n kans route add default via 10.9.0.1; }
one() { v=$1; peer=$2; id=ka-$v-$peer; B=$W/$id; mkdir -p "$B/img"
  echo "=== $v, peer $peer after restore"
  net; python3 "$H/server.py" & srv=$!; sleep 1
  (cd "$B" && "$D/$v/runsc" spec -- python3 /client.py 10.9.0.1 && python3 - "$D/rootfs" <<'P'
import json,sys
c=json.load(open('config.json')); c['root']={'path':sys.argv[1],'readonly':True}; c['process']['terminal']=False
for n in c['linux']['namespaces']:
    if n['type']=='network': n['path']='/var/run/netns/kans'
json.dump(c,open('config.json','w'))
P
  )
  R="$D/$v/runsc --root=$B/state --debug --debug-log=$B/log/"
  $R run --detach --bundle "$B" $id > "$B/out1" 2>&1 < /dev/null; sleep 2; echo "before checkpoint: $(cat "$B/out1")"
  $R checkpoint --image-path="$B/img" $id; echo "checkpoint rc=$?"; $R delete --force $id 2>/dev/null
  net
  [ $peer = unreachable ] && iptables -I INPUT -i kah -j DROP
  timeout 25 tcpdump -i kah -nn -l 'tcp and src host 10.9.0.2' > "$B/cap" 2>/dev/null & cap=$!; sleep 1
  $R restore --detach --bundle "$B" --image-path="$B/img" $id > "$B/out2" 2>&1 < /dev/null; echo "restore rc=$?"
  sleep 20
  echo "segments sent by the sandbox in 20s after restore: $(grep -c ' IP ' "$B/cap")"; head -5 "$B/cap"
  echo "application: $(tr -d '\0' < "$B/out2" | grep . || echo 'still blocked in recv')"; echo "container: $($R state $id | grep '"status"')"
  [ $peer = unreachable ] && iptables -D INPUT -i kah -j DROP
  $R delete --force $id 2>/dev/null; kill $srv $cap 2>/dev/null; wait $srv $cap 2>/dev/null; umount "$B/state/null-netns" 2>/dev/null; }
for v in before after; do one $v unreachable; one $v alive; done
ip netns del kans; ip link del kah 2>/dev/null; rm -rf "${W:?}"; exit 0
