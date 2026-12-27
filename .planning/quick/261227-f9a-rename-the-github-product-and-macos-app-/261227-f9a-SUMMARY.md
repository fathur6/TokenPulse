---
status: complete
---

# TokenPulse branding

GitHub now uses `fathur6/TokenPulse`. The release and update-manifest URLs use the
new repository name, and the old repository links still resolve. The Windows
updater uses the new URL for future builds.

The macOS display name, dashboard and Settings titles, package names and login
launch path use TokenPulse. The renamed v1.5.20 (28) candidate ran from
`/Applications/TokenPulse.app` through the existing login agent. The SQLite ledger
retained 1,578 quota snapshots and 17,590 usage observations, the cache was
readable and all four report files remained present. The app identity is
preserved across the rename.

All 349 Swift tests passed. Rust reported 23 passed and two ignored. The DMG and
ZIP passed strict app-signature verification. The pending quota-release candidate
and GitHub branding update are independent. The Linear gate still applies to the
macOS release tag.
