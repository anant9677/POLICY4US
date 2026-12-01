# Removing the macOS "unidentified developer" warning (Gatekeeper)

## What you'll see right now

`POLICY4US-<version>-macOS.dmg` is only **ad-hoc signed** (a self-signature,
free, built in automatically by `build_dmg.sh`). That's enough for the app to
run on *your own* Mac, but when someone else downloads it from the website,
double-clicking it will show:

> "POLICY4US.app" can't be opened because Apple cannot check it for
> malicious software.

The workaround (fine to tell users, but friction on first impression):
right-click (not double-click) the app and choose **Open**, or go to
**System Settings → Privacy & Security** and click **Open Anyway**.

## What actually removes the warning

Two things, both from Apple, both required together:

1. **A paid Apple Developer Program membership — $99/year.** Enroll at
   https://developer.apple.com/programs/enroll/ with your own Apple ID.
   This gives you a **Developer ID Application** certificate (create it
   under Certificates, Identifiers & Profiles in the developer portal, or
   via Xcode → Settings → Accounts → Manage Certificates).
2. **Notarization** — after signing with that real certificate, you submit
   the build to Apple's automated scanner. This needs an **app-specific
   password** (not your normal Apple ID password): generate one at
   https://appleid.apple.com/account/manage under "App-Specific Passwords".

`build_dmg.sh` already supports this end-to-end — it's just waiting on your
credentials. In your own Terminal (never paste these into a chat with
Claude), before running the script:

```bash
export APPLE_SIGNING_IDENTITY="Developer ID Application: Anant Kumar Pathak (TEAMID)"
export APPLE_ID="you@example.com"
export APPLE_TEAM_ID="TEAMID"
export APPLE_APP_PASSWORD="xxxx-xxxx-xxxx-xxxx"
bash mac/build_dmg.sh
```

(`TEAMID` is the 10-character Team ID shown in the developer portal's
Membership page. Find your exact certificate name with
`security find-identity -v -p codesigning`.)

With those four variables set, the script will:
- codesign the app with your real Developer ID, hardened runtime enabled,
  using `mac/entitlements.plist` (already set up -- it allows the bundled,
  unsigned R package libraries to load, and lets the app reach its own
  local Shiny server and GitHub for update checks),
- submit the finished `.dmg` to Apple's `notarytool` and wait for the result,
- staple the notarization ticket to the `.dmg` so it works offline too.

The final "Done" message will tell you plainly whether the build ended up
notarized or fell back to ad-hoc.

## Is it worth it right now?

$99/year is a real, recurring cost for a side project. If POLICY4US is
still in an early/soft-launch phase, shipping with the ad-hoc dmg plus a
clear "right-click → Open" note on the download page is a completely
reasonable interim choice -- plenty of small macOS tools ship this way.
Notarization is worth doing once download numbers (or how first impressions
matter to you) justify the cost.
