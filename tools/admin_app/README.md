# Mm Lang Exam Licence Admin

Smith's offline key-issuing app for Mm Lang Exam Pro. **1 device = 1 key**
(Ed25519 signed, device-bound — same proven scheme as Mm Exam / Mm Code /
Mm Shop).

- Tracks: Korea / Japan / English / China — **19,000 MMK** each
- ALL bundle — **49,000 MMK**
- Buyers send their in-app **Device code** to Smith on Telegram
  **@hidecard1**; Smith issues a key here and sends it back. The key only
  verifies on that device. Reinstalling the user app changes the Device
  code, so a key must be re-issued after reinstall.

## First use

1. Set a PIN (4–6 digits). Required on launch and after 2 minutes in the
   background; wrong entries are rate-limited. **A forgotten PIN cannot be
   recovered** — clearing app data is the only way back, and that deletes
   the stored seed + sales log. Export CSV regularly.
2. Import the private seed: paste the 64-hex seed, or enter the path of
   `licence-seed.hex` and tap *Import from file*. The seed is stored only
   in app-private storage. **Never commit the seed to this repo** (it lives
   outside the repo at `~/workspace/mm-lang-exam/private/licence-seed.hex`
   on Smith's machine — keep an offline USB/paper backup). The app checks
   the seed against the user app's embedded public key and refuses to
   issue keys on mismatch.
3. Issue: pick track/bundle, paste the buyer's Device code, check the
   price, tap *Issue key*, copy the key and send it to the buyer. Every
   issue is added to the sales log (date / serial / track / device /
   price / buyer / note / key).
4. Sales tab: search, copy keys, **Save CSV file** (app documents folder)
   or copy CSV; CSV import restores a log on a new device.

## Key format

`MMLANG-<KOR|JPN|ENG|CHN|ALL>-<SERIAL8>-<DEV8>-<base32 Ed25519 signature>`

Signature covers `MMLANG|v1|<TAG>|<SERIAL>|<sha512(device code) hex 32>`.
The user app verifies offline against the embedded public key in
`lib/src/licence.dart` (copied verbatim into this app's `lib/src/` —
keep the two copies in sync). Old placeholder `MLE1-...` keys do not
verify.

## Build

CI: `.github/workflows/admin.yml` (analyze + test, Android + Windows
artifacts on push to `tools/admin_app/**`; macOS via manual dispatch with
`include_macos=true`).

Local: `flutter pub get && flutter test && flutter build apk --release`
(or `flutter build windows --release`).
