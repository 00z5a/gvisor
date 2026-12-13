cd /tmp/p
./loop wait & P=$!; sleep 2
timeout 60 gdb -nx -batch -iex 'set auto-load safe-path /' -p $P -ex 'p tlsvar' 2>&1 | grep -E '^\$|annot|nable|libthread|rror|warning' | grep -v -E 'hardware'
kill $P
