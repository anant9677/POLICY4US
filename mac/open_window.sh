#!/bin/bash
# Opens POLICY4US in its own app-style window (Chrome/Edge/Brave), else the default browser.
URL="$1"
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
