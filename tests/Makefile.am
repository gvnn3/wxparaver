# Test suite: 'make check'. See README.md for the test data.

TEST_EXTENSIONS = .sh
SH_LOG_COMPILER = $(SHELL)

AM_TESTS_ENVIRONMENT = \
	srcdir='$(srcdir)'; export srcdir; \
	top_srcdir='$(top_srcdir)'; export top_srcdir; \
	top_builddir='$(top_builddir)'; export top_builddir; \
	PARAVER_DIR="$${PARAVER_DIR-$(PARAVER_DIR)}"; export PARAVER_DIR;

TESTS = \
	version.sh \
	image-cache_MPKI.sh \
	image-multispectral_MPI_metrics.sh \
	image-multispectral_scalar_metrics.sh \
	image-mutispectral_link2src.sh \
	image-semantic_module.sh \
	image-some_prv_views.sh \
	gui.sh

EXTRA_DIST = $(TESTS) common.sh README.md
