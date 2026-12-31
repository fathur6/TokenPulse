---
status: complete
---

# KilangAPI quota and charts

- Settings validates a KilangAPI API key against the quota endpoint before saving it to Keychain. Saving the key enables monitoring, and the monitoring switch pauses polling and hides the card and series.
- The Usage charts show cumulative key spend in MYR. The Quota charts show effective credits available to that key in MYR. The menu also displays an optional spend cap and credit expiry dates.
- History retains hourly samples for up to 30 days and starts at the first successful poll. Failed refreshes retain only history belonging to the current key.
- Verified the authenticated endpoint response using an existing local KilangAPI credential. The Personal browser connector returned HTTP 429, and the dashboard did not render through native browser access.
- All 358 Swift tests passed, and the unsigned macOS Release build succeeded.
