cd /tmp/p
echo "== breakpoint in a 3-iteration loop"
timeout 60 gdb -nx -batch -iex 'set auto-load safe-path /' -ex 'break tick' -ex run -ex 'p n' -ex continue -ex 'p n' -ex continue -ex 'p n' -ex continue ./loop 2>&1 | grep -E '^Breakpoint|^\$|done|exited|SIG|rror|annot|nable' 
echo "== attach and read a TLS variable"
./loop wait & P=$!; sleep 1
timeout 60 gdb -nx -batch -iex 'set auto-load safe-path /' -p $P -ex 'p tlsvar' -ex 'bt 2' 2>&1 | grep -E '^\$|^#|SIG|rror|annot|nable|libthread|Unable'
kill $P
