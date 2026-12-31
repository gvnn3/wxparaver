# wxparaver test suite

Run with `make check` after building. The tests drive `src/wxparaver.bin` in
the build tree against the paraver-kernel it was configured with
(`--with-paraver`); set `WXPARAVER` to test another binary.

Every test opens the main window, so a display is needed: on macOS a logged-in
session, elsewhere `$DISPLAY` (for instance `xvfb-run -a make check`). Tests
are skipped when there is none.

| Test | Checks |
|---|---|
| `version.sh` | `wxparaver -v` succeeds |
| `image-*.sh` | `wxparaver -i trace cfg` succeeds for every trace and writes PNG images, with 4 OpenMP threads |
| `gui.sh` | the interactive GUI loads a trace with two cfgs and stays up; a batch `-i` export started meanwhile works and does not close it |

`gui.sh` is skipped when a wxparaver of the same user is already running:
in single-instance mode it would hand its command line to that session.

## Test data

The traces are too large for this repository (about 290 MB), so they live
outside it and are shared with the paraver-kernel test suite. The directory is
looked up in this order:

1. `$PARAVER_TESTDATA`
2. `../paraver-testdata` next to the source tree
3. `../using_paraver` next to the source tree

Tests that need data are skipped when none is found.

The CI workflows check out https://github.com/gvnn3/paraver-testdata (Git LFS),
fetch the two small traces only, and fail when a test is skipped.

Expected contents:

- traces (`.prv`, `.pcf`, `.row`): `nemo.new_pt2pt.48.6.nopers.1it`,
  `nemo.new_pt2pt.96.6.nopers.1it`, and `nemo.new_pt2pt.48.6.nopers`
  (large; only used with `PARAVER_TEST_FULL=1`)
- cfgs: `cache_MPKI`, `multispectral_MPI_metrics`,
  `multispectral_scalar_metrics`, `mutispectral_link2src`, `semantic_module`,
  `some_prv_views`

## Options

- `PARAVER_TEST_FULL=1`: also run the large trace
- `PARAVER_TEST_TIMEOUT=N`: seconds allowed per `wxparaver` run (default 300)
- `PARAVER_TEST_GUI_WAIT=N`: seconds `gui.sh` gives the GUI to load (default 15)

Each test runs with a private `HOME`, so `~/.paraver` is neither read nor
written; every run therefore starts from fresh preferences. wxparaver then
stops at a dialog when none of the default external text editors and PDF
readers can be run, so a stub `xdg-open` is put first in `PATH`. On macOS the
default is `open`, which needs no stub.
