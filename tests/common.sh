# Shared helpers for the wxparaver test suite. Sourced, not executed.
#
# Environment:
#   WXPARAVER          wxparaver binary to test (default: src/wxparaver.bin in
#                      the build tree)
#   PARAVER_DIR        prefix of the paraver-kernel the binary was built with
#   PARAVER_TESTDATA   directory holding the traces and cfgs; when unset,
#                      ../paraver-testdata and ../using_paraver next to the
#                      source tree are tried. Tests needing data are skipped
#                      (exit 77) when none is found.
#   PARAVER_TEST_FULL  set to 1 to also run the large traces
#   PARAVER_TEST_TIMEOUT  seconds allowed per wxparaver run (default 300)

set -u

: "${srcdir:=.}"
: "${top_srcdir:=$srcdir/..}"
: "${top_builddir:=..}"
: "${WXPARAVER:=$top_builddir/src/wxparaver.bin}"
: "${PARAVER_DIR:=}"
: "${PARAVER_TEST_TIMEOUT:=300}"

TRACES_QUICK="nemo.new_pt2pt.48.6.nopers.1it nemo.new_pt2pt.96.6.nopers.1it"
TRACES_FULL="nemo.new_pt2pt.48.6.nopers"

# Worker threads are what the GUI has to cope with, whatever the host has.
OMP_NUM_THREADS=4
export OMP_NUM_THREADS

fail()
{
  echo "FAIL: $*" >&2
  exit 1
}

skip()
{
  echo "SKIP: $*" >&2
  exit 77
}

# Absolute path of a directory.
abs_dir()
{
  ( cd "$1" 2>/dev/null && pwd )
}

case $WXPARAVER in
  /*) ;;
  *) WXPARAVER=$(abs_dir "$(dirname "$WXPARAVER")")/$(basename "$WXPARAVER") ;;
esac

# The binary in the build tree is linked against the installed kernel.
if test -n "$PARAVER_DIR"; then
  : "${PARAVER_HOME:=$PARAVER_DIR}"
  export PARAVER_HOME
  LD_LIBRARY_PATH=$PARAVER_DIR/lib/paraver-kernel:$PARAVER_DIR/lib64/paraver-kernel${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
  export LD_LIBRARY_PATH
fi

# Work in a scratch directory with a private HOME, so that the user's
# ~/.paraver preferences and sessions are neither used nor modified.
WORKDIR=$(mktemp -d "${TMPDIR:-/tmp}/wxparaver-test.XXXXXX") || fail "mktemp"

GUI_PID=
cleanup()
{
  test -z "$GUI_PID" || kill -9 "$GUI_PID" 2>/dev/null
  case $WORKDIR in
    */wxparaver-test.*) rm -rf "$WORKDIR" ;;
  esac
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

HOME=$WORKDIR/home
export HOME
mkdir -p "$HOME" "$WORKDIR/bin"

# With fresh preferences wxparaver probes the default external applications
# with '--version' and stops at a dialog when none answers. macOS has 'open',
# which is accepted without a probe; elsewhere provide the first default.
printf '#!/bin/sh\nexit 0\n' > "$WORKDIR/bin/xdg-open"
chmod +x "$WORKDIR/bin/xdg-open"
PATH=$WORKDIR/bin:$PATH
export PATH

need_wxparaver()
{
  test -x "$WXPARAVER" || fail "wxparaver not found: $WXPARAVER"
}

# wxparaver opens its main window even for --version and for batch runs.
need_display()
{
  case $(uname) in
    Darwin) ;;
    *) test -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ||
         skip "no display; run under xvfb-run" ;;
  esac
}

# Sets TESTDATA or skips the test.
need_testdata()
{
  if test -n "${PARAVER_TESTDATA:-}" && ! test -d "$PARAVER_TESTDATA"; then
    fail "PARAVER_TESTDATA is not a directory: $PARAVER_TESTDATA"
  fi
  for d in "${PARAVER_TESTDATA:-}" \
           "$top_srcdir/../paraver-testdata" \
           "$top_srcdir/../using_paraver"; do
    if test -n "$d" && test -d "$d"; then
      TESTDATA=$(abs_dir "$d")
      return 0
    fi
  done
  skip "no test data; set PARAVER_TESTDATA (see tests/README.md)"
}

traces()
{
  if test "${PARAVER_TEST_FULL:-0}" = 1; then
    echo "$TRACES_QUICK $TRACES_FULL"
  else
    echo "$TRACES_QUICK"
  fi
}

# run_limited LOG CMD...: runs CMD with output in LOG and returns its exit
# status; kills it and fails the test after PARAVER_TEST_TIMEOUT seconds.
run_limited()
{
  rl_log=$1
  shift
  "$@" > "$rl_log" 2>&1 &
  rl_pid=$!
  ( sleep "$PARAVER_TEST_TIMEOUT"; kill -9 "$rl_pid" 2>/dev/null ) > /dev/null 2>&1 &
  rl_dog=$!
  wait "$rl_pid"
  rl_rc=$?
  if kill "$rl_dog" 2>/dev/null; then
    wait "$rl_dog" 2>/dev/null
  else
    cat "$rl_log" >&2
    fail "timed out after ${PARAVER_TEST_TIMEOUT}s: $*"
  fi
  return $rl_rc
}

is_png()
{
  test "$(od -An -tx1 -N8 "$1" | tr -d ' \n')" = 89504e470d0a1a0a
}

# export_images DIR TRACE CFG: runs 'wxparaver -i' in DIR and requires
# success and at least one image, all of them PNG files.
export_images()
{
  ei_dir=$1
  ei_trace=$2
  ei_cfg=$3
  mkdir -p "$ei_dir"
  ei_rc=0
  ( cd "$ei_dir" && run_limited "$ei_dir/log" \
      "$WXPARAVER" -i "$TESTDATA/$ei_trace.prv" "$TESTDATA/$ei_cfg.cfg" ) || ei_rc=$?
  if test "$ei_rc" -ne 0; then
    cat "$ei_dir/log" >&2
    fail "$ei_trace + $ei_cfg: exit status $ei_rc"
  fi
  ei_count=0
  for ei_png in "$ei_dir"/*.png; do
    test -f "$ei_png" || continue
    is_png "$ei_png" || fail "$ei_trace + $ei_cfg: not a PNG file: $ei_png"
    ei_count=$((ei_count + 1))
  done
  if test "$ei_count" -eq 0; then
    cat "$ei_dir/log" >&2
    fail "$ei_trace + $ei_cfg: no image written"
  fi
  echo "ok: $ei_trace + $ei_cfg: $ei_count images"
}

# check_image CFG: exports the images of CFG for every trace.
check_image()
{
  ci_cfg=$1
  need_wxparaver
  need_display
  need_testdata
  test -f "$TESTDATA/$ci_cfg.cfg" || skip "$ci_cfg.cfg not in $TESTDATA"

  ci_ran=0
  for ci_trace in $(traces); do
    test -f "$TESTDATA/$ci_trace.prv" || continue
    ci_ran=1
    export_images "$WORKDIR/$ci_trace.$ci_cfg" "$ci_trace" "$ci_cfg"
  done
  test "$ci_ran" -eq 1 || skip "no traces in $TESTDATA"
}
