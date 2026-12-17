#!/bin/bash
# Unprivileged arm64 end-to-end check of the ptrace change. Usage: e2e.sh DIR
# DIR holds before/ and after/ (runsc releases) and rootfs/.
D=$(cd "$1" && pwd); R=$D/rootfs; T=/opt/p/ptrace_test
echo "host $(uname -rm) page=$(getconf PAGESIZE) uid=$(id -u) cpu=$(lscpu | sed -n 's/^Model name: *//p' | head -1) gpu=$(nvidia-smi -L 2>/dev/null | head -1 | cut -d'(' -f1)"
sb() { v=$1; shift; timeout 600 "$D/$v/runsc" --rootless --network=none --ignore-cgroups --platform=systrap \
  --debug --debug-log="$D/log-$v/" do --quiet --root="$R" --cwd=/opt/p "$@"; }
nat() { timeout 600 unshare -Urmpf sh -c 'mount -t proc proc "$0/proc" 2>/dev/null || mount --rbind /proc "$0/proc"; mount --rbind /dev "$0/dev"; mount -t tmpfs tmpfs "$0/tmp"; exec chroot "$0" "$@"' "$R" "$@"; }
run() { v=$1; shift; if [ $v = native ]; then nat "$@"; else sb $v "$@"; fi; }
for v in native before after; do
  mkdir -p "$D/log-$v"
  echo "=== $v: kernel"; run $v /bin/sh -c 'uname -r; getconf PAGESIZE'; echo "rc=$?"
  echo "=== $v: gdb"; run $v /bin/sh /opt/p/tls.sh; echo "rc=$?"
  e=""; [ $v = native ] || e="TEST_ON_GVISOR=systrap"
  echo "=== $v: new tests"; run $v /usr/bin/env $e $T --gtest_color=no --gtest_filter='PtraceTest.GetRegSet:PtraceTest.GetSetRegSetTLS' > "$D/new-$v.txt" 2>&1; rc=$?
  grep -E '^\[ +(OK|FAILED|PASSED|SKIPPED) |Which is|Expected|actual|errno' "$D/new-$v.txt" | head -20; echo "rc=$rc"
  echo "=== $v: whole ptrace_test"; run $v /usr/bin/env $e $T --gtest_color=no > "$D/all-$v.txt" 2>&1; rc=$?
  grep -E '^\[ +(FAILED|PASSED) ' "$D/all-$v.txt" | sort -u | head -20; echo "rc=$rc"
done
