#!/bin/bash
# Opens POLICY4US in its own native window.
# Preferred: PolicyViewer, a tiny Swift/WKWebView app compiled into this very
# bundle by build_dmg.sh (Contents/Resources/PolicyViewer) -- a real native
# window, no browser involved at all.
# Fallback (only if PolicyViewer is missing, e.g. an old build): the previous
# Chrome/Edge/Brave/Chromium --app= kiosk-mode trick, then the system default
# browser as a last resort.
URL="$1"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # .../Contents/Resources

if [ -x "$HERE/PolicyViewer" ]; then
  exec "$HERE/PolicyViewer" "$URL"
fi

PROFILE="$HOME/Library/Application Support/POLICY4US/browser-profile"
for B in "/Applications/Google Chrome.app" "$HOME/Applications/Google Chrome.app" \
         "/Applications/Microsoft Edge.app" "/Applications/Brave Browser.app" "/Applications/Chromium.app"; do
  if [ -d "$B" ]; then
    open -na "$B" --args --app="$URL" --user-data-dir="$PROFILE" \
      --no-first-run --no-default-browser-check --window-size=1440,920
    exit 0
  fi
done
open "$URL"
