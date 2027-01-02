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
5. In `paustint/Vein`, **Settings**, **Environments**, create `release`. Under **Deployment branches and tags** choose **Selected**, and add the tag rule `v*`.
6. Set its secrets, then delete `tap_key`, `tap_key.pub` and the exported files:

       base64 -i certificate.p12 | gh secret set MACOS_CERTIFICATE_P12 --env release
       gh secret set MACOS_CERTIFICATE_PASSWORD --env release
       gh secret set NOTARY_KEY_P8 --env release < AuthKey_XXXXXXXXXX.p8
       gh secret set NOTARY_KEY_ID --env release
       gh secret set NOTARY_ISSUER_ID --env release
       gh secret set HOMEBREW_TAP_KEY --env release < tap_key

7. **Settings**, **Rules**, add a tag ruleset for `v*` so that only you create those tags.

## Try it on a Mac

    xcrun notarytool store-credentials vein --key AuthKey_XXXXXXXXXX.p8 --key-id KEYID --issuer ISSUERID
    VEIN_SIGN_IDENTITY="Developer ID Application: NAME (TEAMID)" VEIN_NOTARY_PROFILE=vein scripts/mac-dmg.sh

If codesign answers `ambiguous`, give the SHA-1 from `security find-identity -v -p codesigning`.

## Each release

1. Set `VERSION` in `pkg/app/state.blood`, merge to `main`, and wait for CI.
2. `git tag v0.1.0 && git push origin v0.1.0`
3. The **Release** workflow drafts a release. Install the dmg from it and connect once.
4. Publish the draft. The **Homebrew** workflow updates the cask.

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
