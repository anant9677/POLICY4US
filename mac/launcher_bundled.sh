#!/bin/bash
# POLICY4US.app launcher -- SELF-CONTAINED build (produced by build_dmg.sh).
# Uses the R.framework copy and package library baked into this very app
# bundle at build time, never the system/Homebrew R -- the end user does not
# need R installed at all. R runs in the foreground of the app process (exec):
# macOS ends an app's background children when the app's own process exits.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"              # .../Contents/MacOS
RES="$(cd "$HERE/../Resources" && pwd)"                            # .../Contents/Resources

export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"

R_HOME_DIR="$(cd "$RES"/R.framework/Versions/*/Resources 2>/dev/null && pwd)"
if [ -z "$R_HOME_DIR" ] || [ ! -x "$R_HOME_DIR/bin/Rscript" ]; then
  osascript -e 'display alert "POLICY4US" message "The bundled R runtime is missing or damaged. Please reinstall POLICY4US."'
  exit 1
fi
export R_HOME="$R_HOME_DIR"
export R_LIBS="$RES/library"
export PATH="$R_HOME/bin:/usr/bin:/bin:/usr/sbin:/sbin"
RSCRIPT="$R_HOME/bin/Rscript"

SUPPORT="$HOME/Library/Application Support/POLICY4US"
LOG="$HOME/Library/Logs/POLICY4US.log"
mkdir -p "$SUPPORT" "$HOME/Library/Logs"

# Already running? Just bring up a window.
if [ -f "$SUPPORT/url" ]; then
  URL="$(cat "$SUPPORT/url")"
  if curl -s -o /dev/null --max-time 2 "$URL"; then
    /bin/bash "$RES/open_window.sh" "$URL" >> "$LOG" 2>&1
    exit 0
  fi
  rm -f "$SUPPORT/url"
fi

if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 2000000 ]; then mv -f "$LOG" "$LOG.old"; fi

export POLICY4US_APP_DIR="$RES/app"
export POLICY4US_SUPPORT_DIR="$SUPPORT"
export POLICY4US_OPEN_WINDOW_SCRIPT="$RES/open_window.sh"

# Show a branded loading screen the INSTANT the icon is double-clicked,
# rather than leaving the user looking at nothing while R cold-starts (can
# take several seconds loading all the analysis packages the first time).
# PolicyViewer itself polls $SUPPORT/url and switches to the real app once
# start.R's launch.browser callback below writes it -- see main.swift.
if [ -x "$RES/PolicyViewer" ]; then
  "$RES/PolicyViewer" "@$SUPPORT/url" &
  export POLICY4US_VIEWER_PRELAUNCHED=1
fi

exec "$RSCRIPT" --no-init-file "$RES/start.R" >> "$LOG" 2>&1
