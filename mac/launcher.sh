#!/bin/bash
# POLICY4US.app launcher (installed by install.sh).
# R runs in the FOREGROUND of the app process (exec): macOS (launchd) ends an
# app's background children when the app's own process exits, so a detached R
# was being killed right after start. Closing the POLICY4US window stops R,
# which ends the app.
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

SUPPORT="$HOME/Library/Application Support/POLICY4US"
LOG="$HOME/Library/Logs/POLICY4US.log"
RSCRIPT="__RSCRIPT__"
mkdir -p "$HOME/Library/Logs"

if [ ! -x "$RSCRIPT" ]; then
  for c in /opt/homebrew/bin/Rscript /usr/local/bin/Rscript \
           /Library/Frameworks/R.framework/Resources/bin/Rscript; do
    if [ -x "$c" ]; then RSCRIPT="$c"; break; fi
  done
fi
if [ ! -x "$RSCRIPT" ]; then
  osascript -e 'display alert "POLICY4US" message "R was not found. Install R from https://cran.r-project.org and run install.sh again."'
  exit 1
fi

# Already running? Just bring up a window.
if [ -f "$SUPPORT/url" ]; then
  URL="$(cat "$SUPPORT/url")"
  if curl -s -o /dev/null --max-time 2 "$URL"; then
    /bin/bash "$SUPPORT/open_window.sh" "$URL" >> "$LOG" 2>&1
    exit 0
  fi
  rm -f "$SUPPORT/url"          # stale address from a run that did not shut down cleanly
fi

# Keep the log small
if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 2000000 ]; then mv -f "$LOG" "$LOG.old"; fi

exec "$RSCRIPT" --no-init-file "$SUPPORT/start.R" >> "$LOG" 2>&1
