#!/bin/sh
# Builds menu-scale.m and runs it at several scales on a screen of its own.
# Source GNUstep.sh and build the theme first. Needs Xvfb.
set -eu
here=$(cd "$(dirname "$0")" && pwd); theme=${THEME:-$here/../Cromatica.theme}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ms.XXXX"); screen=
trap '[ -z "$screen" ] || kill "$screen"; rm -rf "$tmp"' EXIT
${CC:-clang} $(gnustep-config --objc-flags) -fblocks "$here/menu-scale.m" -o "$tmp/menu-scale" $(gnustep-config --gui-libs) -lX11
Xvfb -displayfd 5 -screen 0 2400x1600x24 5>"$tmp/display" >/dev/null 2>&1 & screen=$!
while [ ! -s "$tmp/display" ]; do sleep 0.1; done
mkdir -m 700 "$tmp/run"; bad=0
for scale in ${SCALES:-1 1.25 1.5 2}; do
  echo "== $scale"
  DISPLAY=:$(cat "$tmp/display") HOME=$tmp GNUSTEP_HOME=$tmp XDG_RUNTIME_DIR=$tmp/run \
    timeout -k 5 60 "$tmp/menu-scale" -GSTheme "$theme" -GSScaleFactor "$scale" -CromaticaSleeve YES 2>"$tmp/log" || { bad=1; tail -5 "$tmp/log"; }
done
exit $bad
