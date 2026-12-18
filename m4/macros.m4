# AX_PROG_WITH_PARAVER
# --------------------
AC_DEFUN([AX_PROG_WITH_PARAVER],
[
   AC_ARG_WITH(paraver,
      AC_HELP_STRING(
         [--with-paraver@<:@=DIR@:>@],
         [specify paraver install directory (default: PREFIX; if no parameter DIR given: /usr/local)]
      ),
      [if test "${withval}" = "yes" ; then 
          PARAVER_DIR="/usr/local"
       else
          PARAVER_DIR=${withval}
       fi],
      [PARAVER_DIR=${prefix}]
   )

   if test "x$PARAVER_PACKAGE_BUILD" = "xyes" ; then
   
      PARAVER_RPATH_LIB="${libdir##*/}/paraver-kernel"
      AC_MSG_NOTICE([paraver-package build: future paraver-kernel in ${PARAVER_DIR}/${PARAVER_RPATH_LIB}])
      
   else
   
      if test -d "${PARAVER_DIR}/lib" && \
         test -f "${PARAVER_DIR}/lib/libparaver-api.so" || \
         test -f "${PARAVER_DIR}/lib/libparaver-api.a" || \
         test -f "${PARAVER_DIR}/lib/libparaver-api.dylib" ; then
         PARAVER_RPATH_LIB="lib"
      elif test -d "${PARAVER_DIR}/lib64" && \
         test -f "${PARAVER_DIR}/lib64/libparaver-api.so" || \
         test -f "${PARAVER_DIR}/lib64/libparaver-api.a" || \
         test -f "${PARAVER_DIR}/lib64/libparaver-api.dylib" ; then
         PARAVER_RPATH_LIB="lib64"
      elif test -d "${PARAVER_DIR}/lib/paraver-kernel" && \
         test -f "${PARAVER_DIR}/lib/paraver-kernel/libparaver-api.so" || \
         test -f "${PARAVER_DIR}/lib/paraver-kernel/libparaver-api.a" || \
         test -f "${PARAVER_DIR}/lib/paraver-kernel/libparaver-api.dylib" ; then
         PARAVER_RPATH_LIB="lib/paraver-kernel"
      elif test -d "${PARAVER_DIR}/lib64/paraver-kernel" && \
         test -f "${PARAVER_DIR}/lib64/paraver-kernel/libparaver-api.so" || \
         test -f "${PARAVER_DIR}/lib64/paraver-kernel/libparaver-api.a" || \
         test -f "${PARAVER_DIR}/lib64/paraver-kernel/libparaver-api.dylib" ; then
         PARAVER_RPATH_LIB="lib64/paraver-kernel"
      else
         AC_MSG_ERROR([cannot find any paraver installation in ${PARAVER_DIR}])
      fi

      AC_MSG_NOTICE([paraver-kernel installation detected in ${PARAVER_DIR}/${PARAVER_RPATH_LIB}])

   fi  

   PARAVER_LIBDIR=${PARAVER_DIR}/${PARAVER_RPATH_LIB}

#   AC_SUBST(PARAVER_RPATH_LIB)
#   AC_SUBST(PARAVER_LIBDIR)
#   AC_SUBST(PARAVER_DIR)
])



# AX_PROG_ENABLE_DEPENDENCIES_AWARE_INSTALL
# -----------------------------------------
AC_DEFUN([AX_PROG_ENABLE_DEPENDENCIES_AWARE_INSTALL],
[
   AC_ARG_ENABLE(dependencies_aware_install,
      AC_HELP_STRING(
         [--enable-dependencies-aware-install],
         [In the install phase, some execution scripts extend LD_LIBRARY_PATH to include path to dependent libs before calling binaries (default: disabled)]
      ),
      [enable_dependencies_aware_install="${enableval}"],
      [enable_dependencies_aware_install="no"]
   )

   AM_CONDITIONAL([ENABLE_DEPENDENCIES_AWARE_INSTALL], [test "${enable_dependencies_aware_install}" = "yes"] )
])



# AX_PROG_ENABLE_OLD_PCFPARSER
# ----------------------------
AC_DEFUN([AX_PROG_ENABLE_OLD_PCFPARSER],
[
   AC_ARG_ENABLE(old_pcfparser,
      AC_HELP_STRING(
         [--enable-old-pcfparser],
         [enable compilation with old pcfparser (default: disabled)]
      ),
      [enable_old_pcfparser="${enableval}"],
      [enable_old_pcfparser="no"]
   )
   
   if test "${enable_old_pcfparser}" = "yes" ; then
      AC_MSG_NOTICE([Using old pcfparser.])
      AC_DEFINE([OLD_PCFPARSER], 1, [Old pcfparser enabled by user.])
      PCFPARSER_CFLAGS="-I${PARAVER_DIR}/include/pcfparser/old"
   else
      PCFPARSER_CFLAGS="-I${PARAVER_DIR}/include/pcfparser"
   fi
   
   AM_CONDITIONAL(MAKE_OLD_PCFPARSER, test "${enable_old_pcfparser}" = "yes" )
])



# AX_PROG_ENABLE_OMPSS
# --------------------
AC_DEFUN([AX_PROG_ENABLE_OMPSS],
[
   AC_ARG_ENABLE(ompss,
      AC_HELP_STRING(
         [--enable-ompss],
         [enable OmpSs parallel version (default: disabled)]
      ),
      [enable_ompss="${enableval}"],
      [enable_ompss="no"]
   )
   if test "${enable_ompss}" = "yes" ; then
      AC_DEFINE([PARALLEL_ENABLED], 1, [OmpSs parallel version enabled by user.])
      #CXXFLAGS="$CXXFLAGS --instrument"
      #LDFLAGS="$LDFLAGS --instrument -fPIC"
      LDFLAGS="$LDFLAGS -fPIC"
   fi
])



# AX_PROG_ENABLE_OPENMP
# ---------------------
AC_DEFUN([AX_PROG_ENABLE_OPENMP],
[
   AC_ARG_ENABLE(openmp,
      AC_HELP_STRING(
         [--enable-openmp],
         [enable OpenMP parallel version (default: disabled)]
      ),
      [enable_openmp="${enableval}"],
      [enable_openmp="no"]
   )
  
   if test "${enable_openmp}" = "yes" ; then
      AC_DEFINE([PARALLEL_ENABLED], 1, [Parallel version enabled by user.])

      AC_ARG_WITH(libomp,
         AC_HELP_STRING(
            [--with-libomp@<:@=DIR@:>@],
            [LLVM OpenMP runtime (libomp) base install directory, for compilers without -fopenmp driver support such as Apple clang (default: Homebrew libomp)]
         ),
         [LIBOMP_DIR="${withval}"],
         [LIBOMP_DIR=""]
      )

      OPENMP_CXXFLAGS=""
      OPENMP_LDFLAGS=""
      ax_openmp_found="no"

      AC_LANG_PUSH([C++])
      ax_openmp_save_CXXFLAGS="${CXXFLAGS}"
      ax_openmp_save_LIBS="${LIBS}"

      # 1. Compiler driver knows OpenMP (gcc, LLVM clang, icpc...)
      if test "x${LIBOMP_DIR}" = "x" || test "${LIBOMP_DIR}" = "yes" ; then
         AC_MSG_CHECKING([whether ${CXX} accepts -fopenmp])
         CXXFLAGS="${ax_openmp_save_CXXFLAGS} -fopenmp"
         AC_LINK_IFELSE(
            [AC_LANG_PROGRAM([[#include <omp.h>]], [[return omp_get_max_threads() > 0 ? 0 : 1;]])],
            [ax_openmp_found="yes"
             OPENMP_CXXFLAGS="-fopenmp"
             OPENMP_LDFLAGS="-fopenmp"]
         )
         AC_MSG_RESULT([${ax_openmp_found}])
      fi

      # 2. Apple clang: no -fopenmp in the driver, but the front end supports it
      #    and the runtime can be provided by an external libomp.
      if test "${ax_openmp_found}" = "no" ; then
         if test "x${LIBOMP_DIR}" = "x" || test "${LIBOMP_DIR}" = "yes" ; then
            ax_openmp_dirs=""
            if command -v brew > /dev/null 2>&1 ; then
               ax_openmp_dirs=`brew --prefix libomp 2> /dev/null`
            fi
            ax_openmp_dirs="${ax_openmp_dirs} /opt/homebrew/opt/libomp /usr/local/opt/libomp /opt/local"
         else
            ax_openmp_dirs="${LIBOMP_DIR}"
         fi

         for ax_openmp_dir in ${ax_openmp_dirs} ; do
            if test -f "${ax_openmp_dir}/include/omp.h" ; then
               AC_MSG_CHECKING([for OpenMP through libomp in ${ax_openmp_dir}])
               CXXFLAGS="${ax_openmp_save_CXXFLAGS} -Xpreprocessor -fopenmp -I${ax_openmp_dir}/include"
               LIBS="-L${ax_openmp_dir}/lib -lomp ${ax_openmp_save_LIBS}"
               AC_LINK_IFELSE(
                  [AC_LANG_PROGRAM([[#include <omp.h>]], [[return omp_get_max_threads() > 0 ? 0 : 1;]])],
                  [ax_openmp_found="yes"
                   OPENMP_CXXFLAGS="-Xpreprocessor -fopenmp -I${ax_openmp_dir}/include"
                   OPENMP_LDFLAGS="-L${ax_openmp_dir}/lib -lomp"]
               )
               AC_MSG_RESULT([${ax_openmp_found}])
               if test "${ax_openmp_found}" = "yes" ; then
                  break
               fi
            fi
         done
      fi

      CXXFLAGS="${ax_openmp_save_CXXFLAGS}"
      LIBS="${ax_openmp_save_LIBS}"
      AC_LANG_POP([C++])

      if test "${ax_openmp_found}" = "no" ; then
         AC_MSG_ERROR([OpenMP requested but ${CXX} cannot build OpenMP programs. In macOS install libomp (i.e. 'brew install libomp') or use --with-libomp=DIR.])
      fi
   fi
])



# AX_PROG_WITH_EXTRAE
# -------------------
AC_DEFUN([AX_PROG_WITH_EXTRAE],
[
   AC_REQUIRE([AX_PROG_ENABLE_OPENMP])

   AC_ARG_WITH(extrae,
      AC_HELP_STRING(
         [--with-extrae@<:@=DIR@:>@],
         [specify extrae library base install directory. (default: none; if no parameter DIR given: /usr/local) ]
      ),
      [if test "${withval}" = "yes" ; then 
          EXTRAE_DIR="/usr/local"
       else
          EXTRAE_DIR=${withval}
       fi],
      [EXTRAE_DIR=""]
   )
   
   if test "x${EXTRAE_DIR}" != "x" ; then
      AC_MSG_NOTICE([Trying to detect Extrae installation in ${EXTRAE_DIR}])
      if test -d "${EXTRAE_DIR}/lib" && test -f "${EXTRAE_DIR}/lib/libseqtrace.so" ; then
         AC_MSG_NOTICE([Extrae installation found in ${EXTRAE_DIR}/lib])
         CPPFLAGS_EXTRAE="-g -I$EXTRAE_DIR/include"
         CXXFLAGS_EXTRAE="-g -I$EXTRAE_DIR/include"
         CFLAGS_EXTRAE="-g -I$EXTRAE_DIR/include"
         LIBS_EXTRAE="-L$EXTRAE_DIR/lib"
         if test "${enable_openmp_parallel}" = "yes" ; then
            LDFLAGS_EXTRAE="${LIBS_EXTRAE} -lomptrace"
         else
            LDFLAGS_EXTRAE="${LIBS_EXTRAE} -lseqtrace"
         fi
      elif test -d "${EXTRAE_DIR}/lib64" && test -f "${EXTRAE_DIR}/lib64/libseqtrace.so" ; then
         AC_MSG_NOTICE([Extrae installation found in ${EXTRAE_DIR}/lib64])
         CPPFLAGS_EXTRAE="-g -I$EXTRAE_DIR/include"
         CXXFLAGS_EXTRAE="-g -I$EXTRAE_DIR/include"
         CFLAGS_EXTRAE="-g -I$EXTRAE_DIR/include"
         LIBS_EXTRAE="-L$EXTRAE_DIR/lib64"
         if test "${enable_openmp_parallel}" = "yes" ; then
            LDFLAGS_EXTRAE="${LIBS_EXTRAE} -lomptrace"
         else
            LDFLAGS_EXTRAE="${LIBS_EXTRAE} -lseqtrace"
         fi
      else
         AC_MSG_WARN([No Extrae installation found in ${EXTRAE_DIR}])
      fi
   fi
])



# AX_PROG_WITH_OTF2
# -----------------
AC_DEFUN([AX_PROG_WITH_OTF2],
[
   AC_ARG_WITH(otf2,
      AC_HELP_STRING(
         [--with-otf2@<:@=DIR@:>@],
         [specify OTF2 base install directory (default: none; if no DIR parameter given: /usr/local)]
      ),
      [if test "${withval}" = "yes" ; then 
          OTF2_DIR="/usr/local"
       else
          OTF2_DIR=${withval}
       fi],
      [OTF2_DIR=""]
   )
  
   if test "x${OTF2_DIR}" != "x" ; then
      CPPFLAGS_OTF2="-I$OTF2_DIR/include"
      CXXFLAGS_OTF2="-I$OTF2_DIR/include"
      CFLAGS_OTF2="-I$OTF2_DIR/include"
      LIBS_OTF2="-L$OTF2_DIR/lib"
      LDFLAGS_OTF2="-L$OTF2_DIR/lib -lotf2"
   fi     

   AC_SUBST(OTF2_DIR)
])



# AX_PROG_WITH_DEBUG_LEVEL
# ------------------------
AC_DEFUN([AX_PROG_WITH_DEBUG_LEVEL],
[
   AC_ARG_WITH(debug-level,
      AC_HELP_STRING(
         [--with-debug-level@<:@=MODE@:>@],
         [select debug level between "release", "debug" or "none" (default: "none")]
      ),
      [
       if test "${withval}" = "yes" ; then #with
            DEBUG_LEVEL="debug"
       elif test "${withval}" = "no" ; then #without
            DEBUG_LEVEL="release"
       else
            DEBUG_LEVEL=${withval}
       fi],
      [DEBUG_LEVEL="none"]
   )
   
   CPPFLAGS_DEBUG_LEVEL=""
   if test "${DEBUG_LEVEL}" = "none" ; then
      CPPFLAGS_DEBUG_LEVEL=""
      AC_MSG_NOTICE([Debug mode set to ${DEBUG_LEVEL} (${CPPFLAGS_DEBUG_LEVEL})])
   elif test "${DEBUG_LEVEL}" = "release" ; then
      CPPFLAGS_DEBUG_LEVEL="-O2 -g0"
      AC_MSG_NOTICE([Debug mode set to ${DEBUG_LEVEL} (${CPPFLAGS_DEBUG_LEVEL})])
   elif test "${DEBUG_LEVEL}" = "debug" ; then
      CPPFLAGS_DEBUG_LEVEL="-O0 -ggdb3"
      AC_MSG_NOTICE([Debug mode set to ${DEBUG_LEVEL} (${CPPFLAGS_DEBUG_LEVEL})])
   else
      AC_MSG_NOTICE([Incorrect debug mode found in ${DEBUG_LEVEL}])
   fi
])


# AX_PROG_ENABLE_MINGW
# ---------------------
AC_DEFUN([AX_PROG_ENABLE_MINGW],
[
   AC_ARG_ENABLE(mingw,
      AC_HELP_STRING(
         [--enable-mingw],
         [enable flags for MinGw environment (default: disabled)]
      ),
      [enable_mingw="${enableval}"],
      [enable_mingw="no"]
   )

   MINGW_CPPFLAGS=""
   MINGW_LIBS=""

   if test "${enable_mingw}" = "yes" ; then
      MINGW_CPPFLAGS="-Wa,-mbig-obj"
      MINGW_LIBS="-lxml2 -lz -llzma -lshlwapi -lwinpthread -lws2_32"
   fi
   AC_SUBST(MINGW_CPPFLAGS)
   AC_SUBST(MINGW_LIBS)
])


# AX_PROG_ENABLE_WINDOWS_DEBUG_CONSOLE
# ---------------------
AC_DEFUN([AX_PROG_ENABLE_WINDOWS_DEBUG_CONSOLE],
[
   AC_ARG_ENABLE(windows-debug-console,
      AC_HELP_STRING(
         [--enable-windows-debug-console],
         [enable microsoft windows debug console for std output (default: disabled)]
      ),
      [enable_windows_debug_console="${enableval}"],
      [enable_windows_debug_console="no"]
   )


   if test "${enable_windows_debug_console}" = "yes" ; then
      AC_DEFINE([DEBUG_CONSOLE_ENABLED], 1, [Microsoft windows debug console for std output.])
   fi
])
