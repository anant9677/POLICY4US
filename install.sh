#!/bin/bash
# POLICY4US installer for macOS
#   bash install.sh          install / update the app
#   bash install.sh --test   install and run the test suite
#   bash install.sh --uninstall
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(grep -Eo 'APP_VERSION <- "[^"]+"' "$HERE/R/fct_export.R" | cut -d'"' -f2)"
SUPPORT="$HOME/Library/Application Support/POLICY4US"
APP="$HOME/Applications/POLICY4US.app"

say()  { printf "\033[1;34m==>\033[0m %s\n" "$*"; }
fail() { printf "\033[1;31mERROR:\033[0m %s\n" "$*" >&2; exit 1; }

if [ "${1:-}" = "--uninstall" ]; then
  rm -rf "$APP" "$SUPPORT"
  say "POLICY4US removed (your saved projects and exports were not touched)."
  exit 0
fi

[ "$(uname)" = "Darwin" ] || [ -n "${POLICY4US_SIMULATE:-}" ] || fail "This installer is for macOS."

# 0. Remove the launcher of an earlier development build, if present -----------
# Remove the old launcher app only. Its support folder holds no user data (just
# a copy of the app code and the browser-window profile), so it is left in place.
OLD_APP="$HOME/Applications/PolicyLens.app"
if [ -d "$OLD_APP" ]; then
  rm -rf "$OLD_APP"
  say "Removed the old PolicyLens.app launcher (POLICY4US replaces it; your projects are untouched)."
fi

# 1. Find R -------------------------------------------------------------------
RSCRIPT=""
for c in "$(command -v Rscript 2>/dev/null || true)" /opt/homebrew/bin/Rscript /usr/local/bin/Rscript \
         /Library/Frameworks/R.framework/Resources/bin/Rscript; do
  if [ -n "$c" ] && [ -x "$c" ]; then RSCRIPT="$c"; break; fi
done
[ -n "$RSCRIPT" ] || fail "R not found. Install R (4.1 or newer) from https://cran.r-project.org/bin/macosx/ and run this again."
RVER="$("$RSCRIPT" -e 'cat(as.character(getRversion()))')"
"$RSCRIPT" -e 'if (getRversion() < "4.1.0") quit(status = 1)' || fail "R $RVER is too old - POLICY4US needs R 4.1 or newer."
say "Using R $RVER at $RSCRIPT"

# 2. R packages -----------------------------------------------------------------
say "Installing / checking R packages (first time can take a few minutes)..."
LANG=en_US.UTF-8 "$RSCRIPT" "$HERE/mac/install_deps.R" "$HERE/packages.txt" || fail "Package installation failed - see messages above."

# 3. Syntax check -----------------------------------------------------------------
say "Checking app code..."
for f in "$HERE/app.R" "$HERE"/R/*.R; do
  "$RSCRIPT" -e "tryCatch(invisible(parse('$f')), error = function(e) { cat('PARSE ERROR:', conditionMessage(e), '\n'); quit(status = 1) })" \
    || fail "Syntax error in $f"
done

# 4. Optional tests ---------------------------------------------------------------
if [ "${1:-}" = "--test" ]; then
  say "Running test suite..."
  (cd "$HERE/tests" && LANG=en_US.UTF-8 "$RSCRIPT" -e 'r <- testthat::test_dir("testthat", reporter = "summary", stop_on_failure = TRUE)') \
    || fail "Tests failed - app not installed."
fi

# 5. Copy app files -----------------------------------------------------------------
say "Installing app files to $SUPPORT"
mkdir -p "$SUPPORT"
rm -rf "$SUPPORT/app"
mkdir -p "$SUPPORT/app"
cp -R "$HERE/app.R" "$HERE/R" "$HERE/packages.txt" "$SUPPORT/app/"
cp "$HERE/mac/start.R" "$HERE/mac/open_window.sh" "$SUPPORT/"
chmod +x "$SUPPORT/open_window.sh"

# 6. Build POLICY4US.app -----------------------------------------------------------
say "Building $APP"
mkdir -p "$HOME/Applications"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
sed "s/__VERSION__/$VERSION/g" "$HERE/mac/Info.plist" > "$APP/Contents/Info.plist"
sed "s|__RSCRIPT__|$RSCRIPT|" "$HERE/mac/launcher.sh" > "$APP/Contents/MacOS/POLICY4US"
chmod +x "$APP/Contents/MacOS/POLICY4US"

# App icon (built-in macOS tools; skipped quietly if unavailable)
ICONSET="$(mktemp -d)/POLICY4US.iconset"
if mkdir -p "$ICONSET" && command -v sips >/dev/null && command -v iconutil >/dev/null; then
  for s in 16 32 128 256 512; do
    sips -z $s $s "$HERE/mac/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null 2>&1 || true
    d=$((s * 2))
    sips -z $d $d "$HERE/mac/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null 2>&1 || true
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/POLICY4US.icns" 2>/dev/null || true
fi

# Files from a downloaded zip carry a quarantine flag; the app was built locally.
xattr -dr com.apple.quarantine "$APP" "$SUPPORT" 2>/dev/null || true
touch "$APP"

say "Done! POLICY4US $VERSION is in ~/Applications (drag it to the Dock if you like)."
say "Log file: ~/Library/Logs/POLICY4US.log"
open "$APP"
