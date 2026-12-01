#!/bin/bash
# build_dmg.sh -- build a FULLY SELF-CONTAINED POLICY4US.app + .dmg.
# Bundles a copy of your already-installed R.framework and all POLICY4US R
# packages INSIDE the app bundle itself, so whoever downloads the .dmg does
# NOT need R installed at all -- no Terminal, no install.sh, just drag to
# Applications and double-click.
#
# Run this yourself in Terminal, on this same Mac, AFTER install.sh --test has
# already succeeded at least once (it needs a working R + all packages to
# copy from):
#   bash ~/Documents/POLICY4US_Project/PolicyLens/mac/build_dmg.sh
#
# Output: POLICY4US-<version>-macOS.dmg next to this script's project folder.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(grep -Eo 'APP_VERSION <- "[^"]+"' "$HERE/R/fct_export.R" | cut -d'"' -f2)"
BUILD="$HERE/dist_mac"
APP="$BUILD/POLICY4US.app"
DMG_STAGE="$BUILD/dmg_stage"
DMG="$HERE/POLICY4US-$VERSION-macOS.dmg"

say()  { printf "\033[1;34m==>\033[0m %s\n" "$*"; }
fail() { printf "\033[1;31mERROR:\033[0m %s\n" "$*" >&2; exit 1; }

[ "$(uname)" = "Darwin" ] || fail "Run this on macOS."

# 1. Find the already-working R (same search as install.sh) ------------------
RSCRIPT=""
for c in "$(command -v Rscript 2>/dev/null || true)" /opt/homebrew/bin/Rscript /usr/local/bin/Rscript \
         /Library/Frameworks/R.framework/Resources/bin/Rscript; do
  if [ -n "$c" ] && [ -x "$c" ]; then RSCRIPT="$c"; break; fi
done
[ -n "$RSCRIPT" ] || fail "R not found. Run install.sh first so R and the packages are already set up."
R_HOME_SRC="$("$RSCRIPT" -e 'cat(R.home())')"
say "Found R at $RSCRIPT (R_HOME=$R_HOME_SRC)"

# Walk up from R_HOME to find the R.framework root, however deep the
# Versions/<ver>/Resources nesting is on this R build.
d="$R_HOME_SRC"
FRAMEWORK_ROOT=""
while [ "$d" != "/" ]; do
  if [ "$(basename "$d")" = "R.framework" ]; then FRAMEWORK_ROOT="$d"; break; fi
  d="$(dirname "$d")"
done
[ -n "$FRAMEWORK_ROOT" ] || fail "Could not locate R.framework from R_HOME=$R_HOME_SRC (unusual R install -- tell Claude the output of: $RSCRIPT -e 'R.home()')"
say "Framework root: $FRAMEWORK_ROOT"

# 2. Verify packages are already installed (no install here, just a check) ---
say "Checking all packages are already installed..."
"$RSCRIPT" -e '
pkgs <- readLines("'"$HERE"'/packages.txt"); pkgs <- trimws(pkgs[nzchar(trimws(pkgs)) & !startsWith(trimws(pkgs), "#")])
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) { cat("Missing:", paste(missing, collapse=", "), "\n"); quit(status=1) }
cat("All", length(pkgs), "packages present.\n")
' || fail "Some packages are missing -- run install.sh first."

# 3. Clean build dirs ----------------------------------------------------------
say "Cleaning old build..."
rm -rf "$BUILD"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/app"

# 4. Copy R.framework wholesale (this IS the self-contained R runtime) --------
say "Copying R.framework into the app bundle (can take a minute)..."
ditto "$FRAMEWORK_ROOT" "$APP/Contents/Resources/R.framework"

# 5. Copy the extra installed R packages (shiny, ggplot2, quanteda, etc.) -----
say "Copying installed R packages into the app bundle..."
mkdir -p "$APP/Contents/Resources/library"
"$RSCRIPT" -e 'cat(.libPaths(), sep="\n")' | while IFS= read -r lib; do
  [ -d "$lib" ] || continue
  [ "$lib" = "$R_HOME_SRC/library" ] && continue   # already copied via the framework above
  for pkgdir in "$lib"/*/; do
    [ -d "$pkgdir" ] || continue
    pkg="$(basename "$pkgdir")"
    if [ ! -d "$APP/Contents/Resources/library/$pkg" ]; then
      ditto "$pkgdir" "$APP/Contents/Resources/library/$pkg"
    fi
  done
done

# 6. Copy app code -------------------------------------------------------------
cp -R "$HERE/app.R" "$HERE/R" "$HERE/packages.txt" "$APP/Contents/Resources/app/"
# www/ was missing here before -- Shiny serves the navbar logo, favicon and
# self-hosted fonts from it, so without this the app ran with none of them.
[ -d "$HERE/www" ] && cp -R "$HERE/www" "$APP/Contents/Resources/app/"

# 7. Launcher + runtime scripts -------------------------------------------------
cp "$HERE/mac/start_bundled.R" "$APP/Contents/Resources/start.R"
cp "$HERE/mac/open_window.sh" "$APP/Contents/Resources/open_window.sh"
chmod +x "$APP/Contents/Resources/open_window.sh"
cp "$HERE/mac/launcher_bundled.sh" "$APP/Contents/MacOS/POLICY4US"
chmod +x "$APP/Contents/MacOS/POLICY4US"

# 8. Info.plist + icon ----------------------------------------------------------
sed "s/__VERSION__/$VERSION/g" "$HERE/mac/Info.plist" > "$APP/Contents/Info.plist"
ICONSET="$(mktemp -d)/POLICY4US.iconset"
if mkdir -p "$ICONSET" && command -v sips >/dev/null && command -v iconutil >/dev/null; then
  for s in 16 32 128 256 512; do
    sips -z $s $s "$HERE/mac/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null 2>&1 || true
    d2=$((s * 2))
    sips -z $d2 $d2 "$HERE/mac/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null 2>&1 || true
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/POLICY4US.icns" 2>/dev/null || true
fi

# 8.5. Compile PolicyViewer (native window, no browser dependency) ------------
# open_window.sh prefers this: a tiny Swift/WKWebView app that shows the Shiny
# server in its OWN window. Without it, open_window.sh falls back to a
# Chrome/Edge/Brave/Chromium --app= kiosk trick, and on a Mac with none of
# those installed (e.g. only Safari/Firefox) it falls all the way through to
# the system default browser -- a normal tab, not "its own window".
say "Compiling PolicyViewer (native app window)..."
if command -v swiftc >/dev/null; then
  if swiftc -O "$HERE/mac/PolicyViewer/main.swift" -o "$APP/Contents/Resources/PolicyViewer" \
      -framework Cocoa -framework WebKit 2>&1 | tail -20; then
    chmod +x "$APP/Contents/Resources/PolicyViewer"
    say "PolicyViewer compiled."
  else
    say "WARNING: PolicyViewer failed to compile -- will fall back to a browser window."
  fi
else
  say "WARNING: swiftc not found (install Xcode Command Line Tools: xcode-select --install)."
  say "PolicyViewer will be skipped -- will fall back to a browser window."
fi

# 9. Ad-hoc signing (reduces, but does NOT remove, the Gatekeeper warning on
#    first launch -- that needs a paid Apple Developer ID + notarization,
#    which this script cannot do for you) --------------------------------------
say "Ad-hoc signing..."
codesign --force --deep --sign - "$APP" 2>&1 | tail -5 || true
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

say "App bundle built: $APP"
du -sh "$APP" || true

# 10. Smoke test: launch it, wait, check it actually serves --------------------
say "Smoke-testing the self-contained app..."
pkill -f "POLICY4US.app/Contents/Resources/start.R" 2>/dev/null || true
rm -f "$HOME/Library/Application Support/POLICY4US/url"
open "$APP"
OK=0
for i in $(seq 1 20); do
  sleep 1
  if [ -f "$HOME/Library/Application Support/POLICY4US/url" ]; then
    URL="$(cat "$HOME/Library/Application Support/POLICY4US/url")"
    if curl -s -o /dev/null --max-time 3 "$URL"; then OK=1; break; fi
  fi
done
if [ "$OK" = "1" ]; then
  say "Smoke test OK -- app is serving at $URL"
else
  say "WARNING: could not confirm the app started within 20s."
  say "Check the log: tail -50 ~/Library/Logs/POLICY4US.log"
fi
pkill -f "POLICY4US.app/Contents/Resources/start.R" 2>/dev/null || true
osascript -e 'tell application "POLICY4US" to quit' 2>/dev/null || true

# 11. Build the .dmg (with a drag-to-Applications symlink) --------------------
say "Building $DMG"
rm -rf "$DMG_STAGE"; mkdir -p "$DMG_STAGE"
ditto "$APP" "$DMG_STAGE/POLICY4US.app"
ln -s /Applications "$DMG_STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname "POLICY4US $VERSION" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG"

say "Done: $DMG"
du -sh "$DMG" || true
say "NOTE: this app is NOT notarized by Apple (that needs a paid $99/yr Apple"
say "Developer ID). People downloading it from the website will likely see a"
say "Gatekeeper warning on first open. Workaround to mention on the download"
say "page: right-click the app (not double-click) and choose Open, or go to"
say "System Settings > Privacy & Security and click 'Open Anyway'."
