#!/bin/bash
#
# Builds a macOS application bundle (Paraver.app) from an installed wxparaver.
#
#   Paraver.app/Contents/Info.plist
#   Paraver.app/Contents/MacOS/wxparaver          <prefix>/bin/wxparaver.bin
#   Paraver.app/Contents/Frameworks/*.dylib       non-system libraries (relocated)
#   Paraver.app/Contents/Resources/Paraver.icns
#   Paraver.app/Contents/Resources/bin/           paramedir, dimemas/prvstats wrappers
#   Paraver.app/Contents/Resources/cfgs/          distributed cfgs (optional)
#   Paraver.app/Contents/Resources/share/         help contents, workspaces.xml, filters, signals
#
# Contents/Resources is what wxparaver and paraver-kernel use as $PARAVER_HOME
# when they run from a bundle (see ParaverConfig::getMacOSResourcesDir).
#

set -e
set -u

SCRIPT_DIR="$( cd "$( dirname "$0" )" && pwd -P )"
SRC_DIR="$( dirname "${SCRIPT_DIR}" )"

PREFIX=""
OUT_DIR="."
APP_NAME="Paraver"
VERSION=""
BUNDLE_ID="es.bsc.tools.wxparaver"
CFGS_DIR=""
ICON=""
SIGN_ID="-"
BUNDLE_DEPS=1

usage()
{
  cat <<EOF
Usage: $0 -p prefix [options]
  -p prefix    Installation prefix of wxparaver (contains bin/wxparaver.bin)
  -o dir       Output directory                 (default: current directory)
  -n name      Application name                 (default: ${APP_NAME})
  -v version   Application version              (default: from 'wxparaver.bin -v')
  -b id        Bundle identifier                (default: ${BUNDLE_ID})
  -c dir       Directory of Paraver cfgs        (default: prefix/cfgs if it exists)
  -i icon      Application icon, .icns or .png  (default: built from icons/logoBSC.png)
  -s identity  Code signing identity            (default: - => ad-hoc signature)
  -D           Do not copy library dependencies into the bundle (not relocatable)
  -h           This help
EOF
}

while getopts "p:o:n:v:b:c:i:s:Dh" opt; do
  case "${opt}" in
    p) PREFIX="${OPTARG}" ;;
    o) OUT_DIR="${OPTARG}" ;;
    n) APP_NAME="${OPTARG}" ;;
    v) VERSION="${OPTARG}" ;;
    b) BUNDLE_ID="${OPTARG}" ;;
    c) CFGS_DIR="${OPTARG}" ;;
    i) ICON="${OPTARG}" ;;
    s) SIGN_ID="${OPTARG}" ;;
    D) BUNDLE_DEPS=0 ;;
    h) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
done

die()
{
  echo "[ERR] $*" >&2
  exit 1
}

[ "$( uname -s )" = "Darwin" ] || die "Application bundles can only be built on macOS."
[ -n "${PREFIX}" ] || { usage; exit 1; }
[ -d "${PREFIX}" ] || die "Prefix ${PREFIX} not found."
PREFIX="$( cd "${PREFIX}" && pwd -P )"
[ -x "${PREFIX}/bin/wxparaver.bin" ] || die "${PREFIX}/bin/wxparaver.bin not found. Run 'make install' first."

mkdir -p "${OUT_DIR}"
OUT_DIR="$( cd "${OUT_DIR}" && pwd -P )"

APP="${OUT_DIR}/${APP_NAME}.app"
CONTENTS="${APP}/Contents"
MACOS="${CONTENTS}/MacOS"
RESOURCES="${CONTENTS}/Resources"
FRAMEWORKS="${CONTENTS}/Frameworks"

WORK="$( mktemp -d "${TMPDIR:-/tmp}/paraver-bundle.XXXXXX" )"
trap 'rm -rf "${WORK}"' EXIT

# ------------------------------------------------------------------------------
# Skeleton
# ------------------------------------------------------------------------------
echo "[MSG] Creating ${APP}"
rm -rf "${APP}"
mkdir -p "${MACOS}" "${RESOURCES}/bin" "${FRAMEWORKS}"

cp -f "${PREFIX}/bin/wxparaver.bin" "${MACOS}/wxparaver"
chmod 755 "${MACOS}/wxparaver"

if [ -x "${PREFIX}/bin/paramedir.bin" ]; then
  cp -f "${PREFIX}/bin/paramedir.bin" "${RESOURCES}/bin/paramedir"
  chmod 755 "${RESOURCES}/bin/paramedir"
fi

for wrapper in dimemas-wrapper.sh prvstats-wrapper.sh; do
  if [ -f "${PREFIX}/bin/${wrapper}" ]; then
    cp -f "${PREFIX}/bin/${wrapper}" "${RESOURCES}/bin/"
    chmod 755 "${RESOURCES}/bin/${wrapper}"
  fi
done

if [ -d "${PREFIX}/share" ]; then
  cp -R "${PREFIX}/share" "${RESOURCES}/share"
fi

if [ -z "${CFGS_DIR}" ] && [ -d "${PREFIX}/cfgs" ]; then
  CFGS_DIR="${PREFIX}/cfgs"
fi
if [ -n "${CFGS_DIR}" ]; then
  [ -d "${CFGS_DIR}" ] || die "cfgs directory ${CFGS_DIR} not found."
  cp -R "${CFGS_DIR}" "${RESOURCES}/cfgs"
else
  mkdir -p "${RESOURCES}/cfgs"
  echo "[WARN] No cfgs found (use -c dir); the bundle carries an empty cfgs directory."
fi

# ------------------------------------------------------------------------------
# Icon
# ------------------------------------------------------------------------------
ICON_FILE="${APP_NAME}.icns"

if [ -z "${ICON}" ]; then
  ICON="${SRC_DIR}/icons/logoBSC.png"
fi
[ -f "${ICON}" ] || die "Icon ${ICON} not found."

case "${ICON}" in
  *.icns)
    cp -f "${ICON}" "${RESOURCES}/${ICON_FILE}"
    ;;
  *)
    ICONSET="${WORK}/${APP_NAME}.iconset"
    mkdir -p "${ICONSET}"
    # Fit the image in a 1024x1024 transparent square, then derive every size
    sips -s format png -Z 1024 "${ICON}" --out "${WORK}/fit.png" > /dev/null
    sips -s format png --padToHeightWidth 1024 1024 "${WORK}/fit.png" --out "${WORK}/square.png" > /dev/null
    for size in 16 32 128 256 512; do
      double=$(( size * 2 ))
      sips -z ${size} ${size}     "${WORK}/square.png" --out "${ICONSET}/icon_${size}x${size}.png"    > /dev/null
      sips -z ${double} ${double} "${WORK}/square.png" --out "${ICONSET}/icon_${size}x${size}@2x.png" > /dev/null
    done
    iconutil -c icns -o "${RESOURCES}/${ICON_FILE}" "${ICONSET}"
    ;;
esac

# ------------------------------------------------------------------------------
# Info.plist
# ------------------------------------------------------------------------------
if [ -z "${VERSION}" ]; then
  VERSION="$( "${MACOS}/wxparaver" -v 2> /dev/null | grep -Eo '[0-9]+(\.[0-9]+)+' | head -n 1 || true )"
fi
if [ -z "${VERSION}" ]; then
  VERSION="$( sed -n 's/^AC_INIT(wxparaver, *\([0-9.]*\).*/\1/p' "${SRC_DIR}/configure.ac" | head -n 1 )"
fi
[ -n "${VERSION}" ] || die "Unable to find out the version; use -v."

MIN_MACOS="$( otool -l "${MACOS}/wxparaver" | awk '$1 == "minos" { print $2; exit }' )"
[ -n "${MIN_MACOS}" ] || MIN_MACOS="11.0"

sed -e "s|@APP_NAME@|${APP_NAME}|g" \
    -e "s|@BUNDLE_ID@|${BUNDLE_ID}|g" \
    -e "s|@VERSION@|${VERSION}|g" \
    -e "s|@ICON_FILE@|${ICON_FILE}|g" \
    -e "s|@MIN_MACOS@|${MIN_MACOS}|g" \
    "${SCRIPT_DIR}/Info.plist.in" > "${CONTENTS}/Info.plist"
plutil -lint "${CONTENTS}/Info.plist" > /dev/null || die "Generated Info.plist is not valid."

printf 'APPL????' > "${CONTENTS}/PkgInfo"

# ------------------------------------------------------------------------------
# Library dependencies
# ------------------------------------------------------------------------------

is_system_lib()
{
  case "$1" in
    /usr/lib/*|/System/*) return 0 ;;
    *) return 1 ;;
  esac
}

# deps_of binary => install names it depends on (without its own id)
deps_of()
{
  local own_id
  own_id="$( otool -D "$1" | sed -n '2p' )"
  otool -L "$1" | sed '1d' | awk '{ print $1 }' | while read -r dep; do
    [ "${dep}" = "${own_id}" ] || echo "${dep}"
  done
}

# resolve install_name original_file_of_the_referrer => real path of the library
resolve_dep()
{
  local dep="$1"
  local referrer_dir
  referrer_dir="$( dirname "$2" )"
  local candidate=""
  local name
  local rpath

  case "${dep}" in
    @loader_path/*|@executable_path/*)
      candidate="${referrer_dir}/${dep#@*/}"
      ;;
    @rpath/*)
      name="${dep#@rpath/}"
      for rpath in $( otool -l "$2" | awk '$1 == "cmd" { rp = ( $2 == "LC_RPATH" ) } rp && $1 == "path" { print $2 }' ); do
        case "${rpath}" in
          @loader_path*|@executable_path*) rpath="${referrer_dir}/${rpath#@*path}" ;;
          /*) ;;
          *) rpath="${referrer_dir}/${rpath}" ;;
        esac
        if [ -f "${rpath}/${name}" ]; then
          candidate="${rpath}/${name}"
          break
        fi
      done
      if [ -z "${candidate}" ]; then
        for rpath in "${referrer_dir}" "${PREFIX}/lib/paraver-kernel" "${PREFIX}/lib64/paraver-kernel" \
                     /opt/homebrew/lib /usr/local/lib; do
          if [ -f "${rpath}/${name}" ]; then
            candidate="${rpath}/${name}"
            break
          fi
        done
      fi
      ;;
    *)
      candidate="${dep}"
      ;;
  esac

  [ -n "${candidate}" ] && [ -f "${candidate}" ] || return 1
  # Canonical path: the same library is often referenced through several symlinks
  ( cd "$( dirname "${candidate}" )" && echo "$( pwd -P )/$( basename "$( readlink -f "${candidate}" )" )" )
}

# MAP lines:  <bundled file>|<original real path>
MAP="${WORK}/map"
QUEUE="${WORK}/queue"
: > "${MAP}"
: > "${QUEUE}"

bundled_name_of()
{
  awk -F'|' -v real="$1" '$2 == real { print $1; exit }' "${MAP}"
}

# relocate bundled_file original_file relative_path_to_Frameworks
relocate()
{
  local target="$1"
  local original="$2"
  local dep
  local real
  local name

  for dep in $( deps_of "${target}" ); do
    is_system_lib "${dep}" && continue

    real="$( resolve_dep "${dep}" "${original}" )" || die "Unable to find library ${dep} needed by ${original}"
    is_system_lib "${real}" && continue

    name="$( bundled_name_of "${real}" )"
    if [ -z "${name}" ]; then
      name="$( basename "${real}" )"
      if [ -e "${FRAMEWORKS}/${name}" ]; then
        die "Two different libraries are named ${name}"
      fi
      cp -f "${real}" "${FRAMEWORKS}/${name}"
      chmod 644 "${FRAMEWORKS}/${name}"
      install_name_tool -id "@rpath/${name}" "${FRAMEWORKS}/${name}" 2> /dev/null
      echo "${name}|${real}" >> "${MAP}"
      echo "${name}|${real}" >> "${QUEUE}"
    fi

    install_name_tool -change "${dep}" "@rpath/${name}" "${target}" 2> /dev/null
  done
}

# set_rpath binary rpath => removes the build rpaths and sets the bundle one
set_rpath()
{
  local old
  otool -l "$1" | awk '$1 == "cmd" { rp = ( $2 == "LC_RPATH" ) } rp && $1 == "path" { print $2 }' | \
  while read -r old; do
    install_name_tool -delete_rpath "${old}" "$1" 2> /dev/null || true
  done
  install_name_tool -add_rpath "$2" "$1" 2> /dev/null
}

if [ ${BUNDLE_DEPS} -eq 1 ]; then
  echo "[MSG] Copying library dependencies"

  relocate "${MACOS}/wxparaver" "${PREFIX}/bin/wxparaver.bin"
  set_rpath "${MACOS}/wxparaver" "@executable_path/../Frameworks"

  if [ -x "${RESOURCES}/bin/paramedir" ]; then
    relocate "${RESOURCES}/bin/paramedir" "${PREFIX}/bin/paramedir.bin"
    set_rpath "${RESOURCES}/bin/paramedir" "@executable_path/../../Frameworks"
  fi

  # Libraries needed by the libraries, until nothing new shows up
  done_lines=0
  while [ "${done_lines}" -lt "$( wc -l < "${QUEUE}" )" ]; do
    done_lines=$(( done_lines + 1 ))
    line="$( sed -n "${done_lines}p" "${QUEUE}" )"
    relocate "${FRAMEWORKS}/${line%%|*}" "${line#*|}"
    set_rpath "${FRAMEWORKS}/${line%%|*}" "@loader_path"
  done

  echo "[MSG] $( wc -l < "${MAP}" | tr -d ' ' ) libraries copied to Contents/Frameworks"
else
  rmdir "${FRAMEWORKS}"
  echo "[WARN] Library dependencies not copied: the bundle only works on this machine."
fi

# ------------------------------------------------------------------------------
# Code signature (mandatory on Apple Silicon once a binary has been modified)
# ------------------------------------------------------------------------------
echo "[MSG] Signing (identity: ${SIGN_ID})"
if [ -d "${FRAMEWORKS}" ]; then
  for lib in "${FRAMEWORKS}"/*.dylib; do
    [ -f "${lib}" ] && codesign --force --sign "${SIGN_ID}" "${lib}" 2> /dev/null
  done
fi
if [ -x "${RESOURCES}/bin/paramedir" ]; then
  codesign --force --sign "${SIGN_ID}" "${RESOURCES}/bin/paramedir" 2> /dev/null
fi
codesign --force --sign "${SIGN_ID}" "${APP}" 2> /dev/null
codesign --verify --deep --strict "${APP}" || die "Code signature verification failed."

# ------------------------------------------------------------------------------
# Check: nothing may point outside the bundle or the system
# ------------------------------------------------------------------------------
if [ ${BUNDLE_DEPS} -eq 1 ]; then
  leaks=0
  for binary in "${MACOS}/wxparaver" "${RESOURCES}/bin/paramedir" "${FRAMEWORKS}"/*.dylib; do
    [ -f "${binary}" ] || continue
    for dep in $( deps_of "${binary}" ); do
      case "${dep}" in
        @rpath/*|/usr/lib/*|/System/*) ;;
        *) echo "[ERR] ${binary} still depends on ${dep}" >&2; leaks=1 ;;
      esac
    done
  done
  [ ${leaks} -eq 0 ] || die "The bundle is not relocatable."
fi

echo "[MSG] Done: ${APP} (version ${VERSION}, $( du -sh "${APP}" | awk '{ print $1 }' ))"
