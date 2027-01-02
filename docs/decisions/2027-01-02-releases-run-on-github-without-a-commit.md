# A release is one run of `release.yml` on `main` that commits nothing

The version follows the last `vX.Y.Z` tag and is written only into the build. The tag is made when the approved draft is published.

**Why:** with no version bump to commit, no bot is needed and nothing bypasses the rules of `main`. The signing secrets are for `main` only,
publishing waits for an approval, and published releases are immutable. A bot that commits the bump, and a program that releases from the desk, were turned down.
The cask is updated in the same run, since a release published with the workflow token starts no other workflow.
**Revisit if:** a build of the source has to know its version (`app.VERSION` is 0.0.0 there), or releases need a written changelog.
