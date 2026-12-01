# Removing the Windows "Windows protected your PC" warning (SmartScreen)

## What you'll see right now

`POLICY4US-<version>-x64.exe` is completely unsigned. The first time someone
runs it on Windows, SmartScreen will show:

> Windows protected your PC
> Microsoft Defender SmartScreen prevented an unrecognized app from
> starting. Running this app might put your PC at risk.

with **"Don't run"** as the default button. The workaround to tell users:
click **More info**, then **Run anyway**.

## What actually removes (or reduces) the warning

Unlike macOS notarization, there's no free fix -- it requires buying a code
signing certificate from a Certificate Authority (DigiCert, SSL.com,
Sectigo, etc.):

- **OV (Organization Validation) certificate** -- roughly $70-250/year.
  Removes the "unknown publisher" line and shows your verified org name
  instead, but SmartScreen's *reputation* warning can still appear on a
  brand-new certificate until enough people have run signed builds from it
  (Microsoft tracks reputation per certificate, not per app).
- **EV (Extended Validation) certificate** -- roughly $300-500/year, needs
  a hardware token or cloud HSM and stricter business-identity checks.
  Gets **instant** SmartScreen reputation -- the warning goes away from the
  very first signed build.

Either way, the CA will need to verify Anant Kumar Pathak / whatever
publisher name is used before issuing it, which can take a few days.

## How the pipeline is already set up for this

`.github/workflows/build-windows-installer.yml` already passes `CSC_LINK`
and `CSC_KEY_PASSWORD` to electron-builder, which signs the `.exe`
automatically whenever they're non-empty, and silently skips signing
(today's behaviour) when they're not. To turn signing on once you have a
certificate, **in the GitHub web UI only** (never share the .pfx or its
password in a chat with Claude):

1. Export your certificate as a `.pfx` file (with a password) from wherever
   the CA issued it.
2. Base64-encode it on your own machine, e.g. on Mac/Linux:
   `base64 -i YourCert.pfx | pbcopy` (or `-o out.txt` and open that file).
3. On GitHub: repo → **Settings → Secrets and variables → Actions → New
   repository secret**:
   - `WINDOWS_CERT_PFX_BASE64` = the base64 text from step 2
   - `WINDOWS_CERT_PASSWORD` = the .pfx password
4. Re-run the "Build Windows installer" workflow. No code or workflow
   change needed -- it picks the secrets up automatically.

## Is it worth it right now?

Given the cost (and the EV route's extra hoops), shipping the unsigned
`.exe` with a clear "click More info → Run anyway, this is expected for a
new, independently-published app" note on the download page is a reasonable
interim choice, same as the macOS ad-hoc build. Revisit once download
volume or first-impression polish justifies the ongoing cost.
