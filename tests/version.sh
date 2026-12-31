#!/bin/sh
# wxparaver -v succeeds and names the package.
. "${srcdir:-.}/common.sh"
need_wxparaver
need_display
rc=0
run_limited "$WORKDIR/log" "$WXPARAVER" -v || rc=$?
cat "$WORKDIR/log"
test "$rc" -eq 0 || fail "-v: exit status $rc"
grep -q "wxparaver" "$WORKDIR/log" || fail "-v: unexpected output"
