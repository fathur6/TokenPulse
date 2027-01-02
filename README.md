# TokenPulse

Tray app for **macOS and Windows** that tracks frontier-model spend in one place:
DeepSeek and MiniMax balances, the ChatGPT Plus quota with its tokenomics, and
how many tokens your local tools actually processed.

macOS is Swift/SwiftUI (`opencode-widget/`); Windows is Tauri 2 (`windows/`).
KilangAPI monitoring is available in the macOS app.

For macOS upgrades from earlier builds, quit the old widget, place
`TokenPulse.app` in Applications and remove the old `OpencodeWidgetApp.app`
from Applications. If you set up the optional LaunchAgent, run
`opencode-widget/install-launch-agent.sh` again to refresh the login path.

## KilangAPI Setup for Hermes — workshop pilot

[Download the v0.1.0 pilot](https://github.com/fathur6/TokenPulse/releases/tag/kilangapi-hermes-setup-v0.1.0)
for macOS or Windows, or get the wizard source from the same release. This
standalone wizard sets KilangAPI as the default provider on a fresh local Hermes
Agent installation using your own KilangAPI Secret Key. It does not install or
update TokenPulse. These pilot builds are unsigned; see the release notes for
setup steps and test status.

## TokenPulse screenshots

These captures show TokenPulse running with real account and usage data. Balances, quota and usage figures reflect the time of capture.

### macOS — Quota and Usage

![TokenPulse v1.5.23 with expanded Quota and Usage charts beside the menu bar panel](docs/images/macos-kilangapi-charts.png)

*The expanded dashboard compares DeepSeek, OpenAI and KilangAPI over the same time window. The orange series shows KilangAPI available credit on the Quota chart and locally recorded input tokens on the Usage chart.*

### macOS — Menu bar

![TokenPulse menu bar panel with provider balances, KilangAPI expiry dates and compact charts](docs/images/macos-menu-bar.png)

*The menu bar panel brings provider balances and OpenAI quota into one view. The KilangAPI card shows available credit in MYR, cumulative spend for the configured key, and separate expiry dates when paid and bonus credit are reported.*

### macOS — Tokenomics

![TokenPulse Tokenomics tab with quota estimates and weekly usage by source](docs/images/macos-tokenomics.png)

*The Tokenomics tab combines local token telemetry with quota measurements and modelled credit estimates. The labels distinguish measured figures from estimates, and the weekly usage breakdown shows which supported client contributed the records.*

### macOS — Provider settings

![TokenPulse provider settings with KilangAPI monitoring configured and enabled](docs/images/macos-provider-settings.png)

*Provider settings control which cards appear and how each provider is connected. The KilangAPI switch enables monitoring, and Configure opens the API key setup.*

### Windows — Tokenomics

![Windows tray panel showing the Tokenomics tab](docs/images/windows-tokenomics.png)

*The Windows tray shows weekly credit and token estimates, the measured quota-window ratio, and access to the month-end report and update controls.*

## Recommended provider — KilangAPI

TokenPulse recommends [KilangAPI](https://kilangapi.com/) for AI-agent developers who want to try multiple models through one gateway and manage prepaid spending in Malaysian Ringgit. The buyer dashboard makes it easy to review credit and request activity, and per-key spend caps help you manage separate tools or projects.

[Visit KilangAPI](https://kilangapi.com/) · [Browse the model catalog](https://api.kilangapi.com/catalog) · [Read the quota guide](https://kilangapi.com/guides/coding-tools/#quota)

The screenshots below are from KilangAPI. Prices, balances, activity and model health reflect the time of capture.

### KilangAPI — Homepage

[![KilangAPI homepage with the gateway overview and recent platform activity](docs/images/kilangapi-homepage.png)](https://kilangapi.com/)

*The homepage introduces the MYR prepaid gateway and shows aggregate platform activity, including recent request status and token counts.*

### KilangAPI — How requests are routed

![KilangAPI diagram showing a client request routed through the gateway to an upstream model](docs/images/kilangapi-request-path.png)

*The request-path diagram shows how a call travels from the client through KilangAPI to an upstream model. The gateway routes the request, meters usage and streams the response back to the client.*

### KilangAPI — Buyer dashboard

[![KilangAPI buyer dashboard showing prepaid credits, seven-day usage and recent requests](docs/images/kilangapi-buyer-overview.png)](https://api.kilangapi.com/dashboard)

*The buyer dashboard shows the prepaid wallet balance, a seven-day usage summary and a request feed across keys. Each visible request lists the model, token counts, credits charged and response status.*

### KilangAPI — Model catalog and cost estimator

[![KilangAPI model catalog with filters, a cost estimator and per-model rates](docs/images/kilangapi-catalog.png)](https://api.kilangapi.com/catalog)

*The catalog lists model availability and rates for input, cached input and output tokens. The cost estimator lets you compare models using the token counts and request volume of your workload.*

### KilangAPI — Model status

![KilangAPI model status table with hourly health, uptime and response latency](docs/images/kilangapi-model-status.png)

*The model status table shows recent health by model, including hourly results, uptime, time to first token and request volume. It provides a reference when investigating slow responses or failed requests.*

## What it does

### Provider cards
DeepSeek balance and MiniMax credit, each with its ringgit estimate. MiniMax can
show API credit, Coding Plan prompts, or both — they are separate products, so a
balance-only account no longer reads "Prompts unavailable".

### Quota with a reset timeline
ChatGPT Plus is shown as two rows — the **5-hour** window and the **weekly**
(168 h) window — each with its remaining percentage, a bar, a server-anchored
elapsed marker and the local reset time. Windows are classified by
`limit_window_seconds`, so a reordered payload cannot mislabel them.

### Tokenomics
Four metrics, each labelled `measured`, `modelled` or `provisional`:

| Metric | Meaning |
|---|---|
| Weekly Credit Equivalent | credits needed to reproduce the weekly quota |
| Weekly Token Capacity | tokens that quota supports at a 15 : 80 : 5 mix |
| Credit-to-Quota Parity | what a purchased balance is worth against the week |
| Quota Window Ratio | the 5-hour quota as a fraction of the weekly one |

Every credit figure also shows its USD value at **500 credits = $20**. The ratio
is measured from this account's own ledger intervals; a reset never enters the
sample.

### Usage and history
Tokens processed this week, active hours, average and peak, split by source —
**OpenCode, Codex and Hermes** — de-duplicated so a mirrored session is counted
once. A 720-hour ledger feeds a 168-hour chart you can pan a day at a time and
hover for that hour's values.

### KilangAPI on macOS

Open **Settings → Providers → KilangAPI → Configure**, paste a buyer API key, and
choose **Validate & Save**. TokenPulse checks the key against KilangAPI and stores
it in macOS Keychain. Turn **Monitor KilangAPI** off to pause quota polling and
hide its card and chart series.

- **Quota and spend** come from a bearer-authenticated `GET https://api.kilangapi.com/v1/quota` on the normal refresh cycle. TokenPulse reads effective available credits, key spend, and any reported spend cap or expiry. The card uses MYR at 10,000 credits per RM1. Recent quota samples are kept locally per configured key, and the last successful sample remains available during a failed refresh.
- **Usage** is measured from input-token records in supported local OpenCode, Codex and Hermes histories. TokenPulse identifies KilangAPI from the configured provider identifier or the `api.kilangapi.com` endpoint, reconciles duplicate records, and stores hourly totals in SQLite. Calls outside supported local histories can contribute to key spend while being absent from the Usage chart.
- **Charts** show KilangAPI in orange in the menu and expanded window. Usage has an orange token scale for the KilangAPI series. Quota shares DeepSeek’s dollar-labelled scale by face value, with RM10 of KilangAPI credit plotted at the $10 level. OpenAI quota uses its percentage projection. An isolated observation appears as a short dash.

See the [KilangAPI quota guide](https://kilangapi.com/guides/coding-tools/#quota).

### Month-end report
The last completed month is archived as CSV and emailed when SMTP is configured.
A failed send keeps the month unmarked so the next refresh retries.

### Updates
Both apps check `version.json` once a day and show a dismissable
`vX.Y.Z available` row that opens the release page. Nothing installs itself.

## Credits

- **minimax-usage-checker** by [AungMyoKyaw](https://github.com/AungMyoKyaw/minimax-usage-checker) — original inspiration and reference implementation
- **Lobe Icons** by [lobehub](https://github.com/lobehub/lobe-icons) — DeepSeek and MiniMax brand icons

## Features

- Menu bar icons showing DeepSeek and MiniMax balances
- Auto-fetches from DeepSeek balance API and MiniMax credit API
- Manual credit entry with save/cancel
- 15-minute auto-refresh
- B&W monochrome design
- DeepSeek remaining history: a 168-hour view with up to 30 days of local hourly snapshots. Green bars are top-ups, gray bars are balance reductions, and left/right controls move both charts together by one day.
- Remaining Quota: a scrollable 168-hour view with up to 30 days of local hourly snapshots. Blue is the DeepSeek balance in USD (left axis); green is the OpenAI remaining percent (right axis, 0/50/100%).
- Durable 12-month ledger: every hourly quota snapshot is stored in a local SQLite database and survives app rebuilds and restarts. The Quota chart history is seeded from this ledger each refresh.
- Click-to-expand charts: pressing either chart opens a floating window at 70% of the screen with Quota on the left and Usage on the right. Hovering a line marks the point and shows its values; hovering a consumption bar highlights it and reports its token count.
- Month-end report: on the last calendar day of each month, a summary plus the month's snapshot data is emailed and archived locally. The recipient is configured in **Settings → Monthly report**; no email is sent until a valid address is entered.

## Release highlights

### v1.3.0: 5-Hour + Weekly OpenAI Quota

The OpenAI card now shows both subscription windows as separate rows — a
**5h** bar directly above the existing **Weekly** bar. Each row has its own
remaining percentage, monochrome usage bar with a server-anchored elapsed
marker, and reset time. The estimated weekly cost stays anchored to the
168-hour window.

Both windows come from the same authenticated `/backend-api/wham/usage`
request and are classified by their `limit_window_seconds` duration
(`18000` = 5h, `604800` = weekly), so a reversed or reordered payload cannot
mislabel them. If one window is missing or malformed, the other is still
shown, and a failed refresh keeps the last known value for each window
independently. The new 5-hour readings are stored additively in the existing
local SQLite ledger; old rows and the DeepSeek/OpenAI usage and cost history
are preserved.

See [docs/releases/v1.3.0.md](docs/releases/v1.3.0.md) for release notes.

### v1.4.0: Legible OpenAI usage line

In the **Usage** chart, DeepSeek keeps the visible leading y-axis while OpenAI
is plotted on a hidden second y-axis with its own zero-based auto-max. OpenAI's
peak reaches the top of the plot and its shape stays proportional to its own
maximum, so small OpenAI token usage stays readable beside DeepSeek's much
larger spikes. Accessibility values still report real token counts.

See [docs/releases/v1.4.0.md](docs/releases/v1.4.0.md) for release notes.

### v1.5.0: Native Provider Settings

The menu footer now includes **Settings** between Refresh and Quit, opening a
single native macOS Providers Settings scene. Configure which provider cards are
visible, set up DeepSeek and MiniMax credentials with validation before a
Keychain save, and view the availability of the existing Codex session for
ChatGPT Plus. Card visibility changes only the presentation: refreshes, charts,
cache, and the local ledger continue to run unchanged.

See [docs/releases/v1.5.0.md](docs/releases/v1.5.0.md) for release notes.

### v1.5.1: Shared-client usage trends restored

The Usage chart plots observed local token history again after the OpenCode data
store moved to `session_message`. Usage is now combined across **OpenCode, Codex
and Hermes** regardless of which app is in front, since all three can consume the
same DeepSeek and OpenAI accounts. Tokens are counted independently of model
pricing (unpriced models still plot, and the cost estimate reports
**unavailable**), and recovered historical hours are written back idempotently
so gaps appear after the next refresh.

See [docs/releases/v1.5.1.md](docs/releases/v1.5.1.md) for release notes.

### v1.5.2: In-app update prompt

The menu now tells you when a newer release exists. Once a day the app fetches
`version.json` from this repository, compares it with the running bundle, and
shows a compact **vX.Y.Z available** row that opens the GitHub release page.
Dismissing a version hides it until an even newer one appears. Checks are
silent, run off the UI thread, and never touch quota, usage or cached history;
malformed manifests and non-HTTPS/non-GitHub links are ignored.

See [docs/releases/v1.5.2.md](docs/releases/v1.5.2.md) for release notes.

### v1.5.5: Configurable monthly report recipient

**Settings → Monthly report** now owns the month-end email: an enable toggle
and a recipient field, stored locally and applied on the next refresh. The
report is sent only when the address is valid; there is no hardcoded recipient
anymore. Provider settings also apply to the live menu immediately.

> **Withdrawn 2026-12-10:** this release also shipped an opt-in iPhone
> companion and Scriptable widget. That surface has been removed while a
> different approach is developed; the code remains in git history.

See [docs/releases/v1.5.5.md](docs/releases/v1.5.5.md) for release notes.

### v1.5.6: Usage & Quota popup

Clicking either chart card opens one large floating window: **Quota on the
left, Usage on the right**, at 70% of the screen. Hovering a line draws a
crosshair and marks each series with its hour and values; hovering a
consumption bar highlights the bar and reports its token total. Both charts
share one time window and pan together by drag or the footer arrows.

See [docs/releases/v1.5.6.md](docs/releases/v1.5.6.md) for release notes.

### v1.5.7: Monthly report email is visible

The Settings window now opens tall enough (440 × 760) to show the whole
**Monthly report** section — enable toggle, recipient field, and validation
line — without scrolling, including for installs that had saved a shorter
window.

See [docs/releases/v1.5.7.md](docs/releases/v1.5.7.md) for release notes.

### v1.5.9: Popup beside the menu bar, Settings on top

The Usage & Quota popup now opens at the top-right, 8 pt under the menu bar and
12 pt from the edge, capped at 1280 × 700 so the charts fill it without spare
height. Settings opens at the top-left at 440 × 632 with the full Monthly report
section visible, and the recipient email now persists correctly across launches.

See [docs/releases/v1.5.9.md](docs/releases/v1.5.9.md) for release notes.

### v1.5.13: Tokenomics with USD, and a working cost estimate

The chart popup gained a **Charts / Tokenomics** switch. Tokenomics shows the
four GPT-6.2 Sol metrics — Weekly Credit Equivalent, Weekly Token Capacity,
Credit-to-Quota Parity and Quota Window Ratio — and every credit figure also
states what it is worth at the purchased rate of **500 credits = USD 20**
(`$0.04` per credit). Each metric is labelled `measured`, `modelled` or
`provisional` so an assumed token mix is never presented as an observation.

The OpenAI card's **"Est. unavailable"** is fixed: models without a list price
are costed from purchased credits, and the ledger sums the hours it can price
instead of blanking the whole figure.

The iPhone companion and Scriptable widget were withdrawn in this release while
a different approach is developed; the macOS dashboard is unchanged.

See [docs/releases/v1.5.13.md](docs/releases/v1.5.13.md) for release notes.

### v1.5.15: Usage block under the metrics

The Tokenomics panel gained a **USAGE · THIS WEEK** block: tokens processed,
active hours of 168, average per active hour and the peak hour, all measured
from the local Codex, OpenCode and Hermes token logs. It is labelled
`local telemetry` and says so plainly — ChatGPT's account analytics have no API,
so this is what the app can prove rather than what the website displays.

See [docs/releases/v1.5.15.md](docs/releases/v1.5.15.md) for release notes.

## Publishing a release
**The tag is the last step.** Tagging before Linear is updated is exactly how the
project update fell nine releases behind (v1.5.3–v1.5.12, backfilled 2026-12-10).
Follow this order:

1. **Open the issue first.** Create or copy the Linear issue in *Frontier Model
   Token Dashboard* and set it to Todo, with the request and acceptance criteria.
   The commit and the record then describe the same thing.
2. **Bump the version** in `opencode-widget/project.yml`,
   `opencode-widget/OpencodeWidgetApp/Info.plist` and
   `OpencodeWidgetApp.xcodeproj/project.pbxproj` (never lower the build).
3. **Verify.** Run `swift test` (all four bundles green), then a Release build,
   then `package-dmg.sh` and `package-zip.sh`. Record both SHA-256 values and
   confirm strict codesign verification with zero AppleDouble entries.
4. **Install over the running app** and confirm the ledger, cache and history
   survived.
5. **Record in Linear before publishing.** Post the project update with
   *Delivered / Verification (checksums) / Health rationale / Limits & next*, and
   set the issue to Done.
6. **Only now publish.** Update `version.json` (`latest`, `build`, `url`,
   `notes`), commit it with the code, tag `vX.Y.Z`, push, and publish the GitHub
   release with the DMG attached.
7. **Close the loop.** Attach the release URL to the issue. Existing installs see
   the update prompt within a day (or on the next launch after that interval).

If step 5 is skipped, step 6 does not happen. That is the point of the order.


## API Approach

### DeepSeek — `/user/balance`

```
GET https://api.deepseek.com/user/balance
Authorization: Bearer <api-key>
```

Returns `balance_infos[].total_balance` as a USD string. This is a public, undocumented endpoint used by the DeepSeek web console. Works with any valid API key.

### MiniMax — `/account/query_balance`

```
GET https://platform.minimax.io/account/query_balance
Authorization: Bearer <api-key>
```

Returns `available_amount` as a USD string. This is the web console's internal balance API. Unlike the documented `/coding_plan/remains` (prompt counts), this returns actual dollar credit. Works with the same API key used for chat/completion.

Both endpoints were discovered by inspecting network requests from their respective web consoles. Neither is documented in official API references.

### Auth

API keys are read from OpenCode's auth config at `~/.local/share/opencode/auth.json`:

```json
{
  "deepseek": {"type": "api", "key": "sk-..."},
  "minimax": {"type": "api", "key": "sk-..."}
}
```

## Build

```bash
cd opencode-widget
xcodegen generate
xcodebuild -scheme OpencodeWidgetApp -configuration Debug build
```

Requires macOS 14+ and Xcode 16+.
