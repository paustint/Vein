# Releasing

| Platform | Package | Needs |
|---|---|---|
| macOS 15+, Apple silicon | `Vein-X.Y.Z-arm64.dmg`, notarised | Developer ID |
| Homebrew | cask in `paustint/homebrew-tap` | the dmg |
| Linux x86-64 and arm64, Ubuntu 24.04 glibc or newer | `.deb`, `.tar.gz` | nothing |

Blood does not build for Intel Macs, so there is no universal binary.

## Set up once

### Apple
1. In Keychain Access, under **My Certificates**, right-click one **Developer ID Application** certificate, **Export**, format `.p12`, and set a password.
2. In App Store Connect, **Users and Access**, **Integrations**, **App Store Connect API**, make a team key with the **Developer** role. Download the `.p8` (offered once) and note the **Key ID** and **Issuer ID**.

### Homebrew
3. Create a public repository `paustint/homebrew-tap` with a README, so that it has a branch.
4. Give it a deploy key that may write:

       ssh-keygen -t ed25519 -N '' -f tap_key -C vein-release
       gh repo deploy-key add tap_key.pub --repo paustint/homebrew-tap --allow-write --title vein-release

### GitHub
5. In `paustint/Vein`, **Settings**, **Environments**, create two, each with the one deployment branch `main`:
   `release`, which holds the secrets, and `publish`, with yourself as required reviewer.
6. Set the secrets, then delete `tap_key`, `tap_key.pub` and the exported files:

       base64 -i certificate.p12 | gh secret set MACOS_CERTIFICATE_P12 --env release
       gh secret set MACOS_CERTIFICATE_PASSWORD --env release
       gh secret set NOTARY_KEY_P8 --env release < AuthKey_XXXXXXXXXX.p8
       gh secret set NOTARY_KEY_ID --env release
       gh secret set NOTARY_ISSUER_ID --env release
       gh secret set HOMEBREW_TAP_KEY --env release < tap_key

7. **Settings**, **Rules**: a tag ruleset for `v*` that forbids updates and deletions. The workflow makes the tags, so creation stays allowed.
8. **Settings**, **General**, **Releases**: turn on immutable releases.

## Try it on a Mac

    xcrun notarytool store-credentials vein --key AuthKey_XXXXXXXXXX.p8 --key-id KEYID --issuer ISSUERID
    VEIN_SIGN_IDENTITY="Developer ID Application: NAME (TEAMID)" VEIN_NOTARY_PROFILE=vein scripts/mac-dmg.sh

If codesign answers `ambiguous`, give the SHA-1 from `security find-identity -v -p codesigning`.

## Each release

    scripts/release.sh            # asks for patch, minor or major
    scripts/release.sh minor

Or on GitHub: **Actions**, **Release**, **Run workflow**, then **Review deployments** when it waits. Both run `.github/workflows/release.yml`:

1. The next version follows the highest `vX.Y.Z` tag. CI must have passed on that commit of `main`; the run waits for it.
2. The packages are built; the Mac one is signed, notarised and opened once. A draft release gets them, with generated notes.
3. The run waits for approval. `release.sh` downloads the dmg to `dist/vX.Y.Z` to try first.
4. Approved, it publishes the release, which makes the tag, and updates the cask.

The script only follows: stop it at any time and run it again to go on. `gh run rerun ID --failed` repeats what failed, and
`gh run cancel ID` drops a release that is not approved.

`VERSION` in the repository stays `0.0.0`. `scripts/set-version.sh` writes the real one in the build, so no release commits to `main` and no bot is needed.

To check where a download was built: `gh attestation verify FILE --repo paustint/Vein`.

Users then run `brew install --cask paustint/tap/vein`, and `brew upgrade` for new versions.

A published release is not replaced: fix it with a new patch version.

## Linux

Tried in CI: the `.deb` installs and draws a frame headless. Not tried in a desktop session.
Passwords are not kept (the toolkit has no Linux keychain) and there are no file dialogs: paths are typed.

## Updates

| Channel | How it updates |
|---|---|
| Homebrew | `brew upgrade` |
| dmg, `.deb`, `.tar.gz` | by hand, from the releases page. The app does not check. |
