#!/bin/bash
# Runs first-key.m under a window manager (the identity plane needs a
# title bar, which needs one), through gnustep-trellis's headless runner.
#   TRELLIS_DIR=<gnustep-trellis checkout> bash theme/tests/first-key.sh THEME OUTDIR
# The WM: $WM (a command, e.g. "openbox"), else the csd-check fake WM built
# from tooling/csd-check/fakewm.c when that's present. Source GNUstep.sh
# and build the theme first. OUTDIR's path must be short (GNUstep's
# sockets: the runner checks).
set -u
here=$(cd "$(dirname "$0")" && pwd); R=$(cd "$here/../.." && pwd)
theme=${1:?theme}; out=$(mkdir -p "${2:?outdir}" && cd "$2" && pwd)
: "${TRELLIS_DIR:?set TRELLIS_DIR to a gnustep-trellis checkout (scripts/run-headless.sh)}"
wm=${WM:-}
if [ -z "$wm" ]; then
  [ -f "$R/tooling/csd-check/fakewm.c" ] || { echo "first-key: set WM to a window manager command" >&2; exit 2; }
  cc -O1 -o "$out/fakewm" "$R/tooling/csd-check/fakewm.c" -lX11 || exit 2
  wm=$out/fakewm
fi
${CC:-clang} $(gnustep-config --objc-flags) "$here/first-key.m" -o "$out/first-key" $(gnustep-config --gui-libs) || exit 2
cat > "$out/inner.sh" <<IN
$wm 2> "$out/wm.log" & w=\$!
sleep 1.5
"$out/first-key" -GSTheme "$theme"; st=\$?
kill \$w 2>/dev/null; wait 2>/dev/null
exit \$st
IN
mkdir -p "$out/h"
cd "$TRELLIS_DIR" && TRELLIS_GNUSTEP_HOME="$out/h" timeout 120 scripts/run-headless.sh bash "$out/inner.sh" 2> "$out/err.log"
