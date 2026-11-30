# Security

Sourcetree+ runs entirely on your Mac. It does not send repository lists or git status to a vendor backend.

## Data handling

- Bookmarks are read from the local Sourcetree configuration.
- Git status uses the system `git` binary against paths on disk.
- Preferences and cached git snapshots are stored under `~/Library/Application Support/SourceTreeSidecar/`.

## Distribution

- Release artifacts are signed with **Developer ID** and **notarized** by Apple.
- Verify downloads using the SHA-256 published in [release.json](release.json) on this site.

## Reporting issues

Open a private security report via [GitHub Security Advisories](https://github.com/lomanoff/sourcetree-/security/advisories/new) or a GitHub Issue if the matter is not sensitive.