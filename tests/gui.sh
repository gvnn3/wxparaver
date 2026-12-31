#!/bin/sh
# The interactive GUI loads a trace and a cfg and stays up, and a batch image
# export started meanwhile neither crashes nor closes it.
. "${srcdir:-.}/common.sh"
need_wxparaver
need_display
need_testdata

trace=nemo.new_pt2pt.48.6.nopers.1it
test -f "$TESTDATA/$trace.prv" || skip "trace not in $TESTDATA"
for cfg in multispectral_MPI_metrics mutispectral_link2src multispectral_scalar_metrics; do
  test -f "$TESTDATA/$cfg.cfg" || skip "$cfg.cfg not in $TESTDATA"
done

# In single-instance mode a second wxparaver hands its command line to the
# one already running for this user, which must not be the user's own session.
if pgrep -u "$(id -u)" -f 'wxparaver\.bin' > /dev/null 2>&1; then
  skip "a wxparaver is already running for this user"
fi

: "${PARAVER_TEST_GUI_WAIT:=15}"

alive()
{
  kill -0 "$GUI_PID" 2>/dev/null
}

gui_died()
{
  wait "$GUI_PID"
  gd_rc=$?
  GUI_PID=
  cat "$WORKDIR/gui.log" >&2
  fail "GUI exited with status $gd_rc $1"
}

# The first cfg has timelines only, so the redraws report progress from the
# OpenMP threads; the second one leaves a histogram last in the window tree.
"$WXPARAVER" "$TESTDATA/$trace.prv" "$TESTDATA/multispectral_MPI_metrics.cfg" \
  "$TESTDATA/mutispectral_link2src.cfg" > "$WORKDIR/gui.log" 2>&1 &
GUI_PID=$!
sleep "$PARAVER_TEST_GUI_WAIT"
alive || gui_died "while loading the trace and the cfgs"
echo "ok: GUI up after ${PARAVER_TEST_GUI_WAIT}s"

# This cfg ends in a derived window, whose parents are not in the window tree
# of the exporting process.
export_images "$WORKDIR/batch" "$trace" multispectral_scalar_metrics
sleep 3
alive || gui_died "after a batch image export"
echo "ok: GUI still up after the batch export"

kill "$GUI_PID" 2>/dev/null
wait "$GUI_PID" 2>/dev/null
GUI_PID=
