# Security Policy & Release Integrity

## Verified Release Pipeline

Every official release of **Night Owl** on GitHub includes:

- `NightOwl-win64.zip` — Portable Windows build (`NightOwl.exe`, `NightOwl.pck`, `steam_api64.dll`, `steam_appid.txt`)
- `NightOwlLauncher.exe` — Self-updating launcher compiled directly from `launcher/Program.cs`
- `manifest.json` — Release tag, filename, exact byte size, and SHA-256 digest
- `SHA256SUMS.txt` — Standard SHA-256 checksums for all release artifacts

## Launcher Security Controls (`launcher/Program.cs`)

The auto-updating launcher is open-source, auditable, and enforces:

1. **TLS 1.2 / 1.3 only** with certificate revocation checks enabled.
2. **Strict HTTPS URL & Host Allowlist:** Only downloads from `api.github.com`, `github.com` (strictly scoped to `RickyBobby-22/night-owl/releases/download/`), and GitHub's official release CDN hosts (`objects.githubusercontent.com`, `release-assets.githubusercontent.com`, `github-releases.githubusercontent.com`). Every HTTP redirect hop is manually re-validated.
3. **Dual Cryptographic SHA-256 Verification:** Downloads both `manifest.json` and `SHA256SUMS.txt`, cross-checks that both agree on the exact 64-hex SHA-256 digest and release tag, and verifies the downloaded zip with a constant-time comparison before extracting a single byte. On mismatch, the download is immediately deleted and aborted.
4. **Zip-Slip & Zip-Bomb Protection:** Rejects archive entries that escape the staging directory (`Path.GetFullPath` boundary check), limits maximum entry count, and enforces download/uncompressed size ceilings.
5. **Atomic Swap with Rollback:** Extracts to a clean staging directory, verifies required game files exist, swaps atomically, and never touches user save data.

## Networking Safety (`net.gd`)

- Multiplayer packets are bounded to 64 KB (both compressed and decompressed) to prevent memory exhaustion.
- Godot `bytes_to_var()` is used without object deserialization (rejecting embedded object payloads).

## Reporting Issues

Please open a GitHub issue or contact the repository owner directly for any security concerns.
