<div align="center">

# quota-watch

[简体中文](README.md) | **English**

A lightweight native macOS desktop glass widget (SwiftUI + AppKit + Rust core) for Apple Silicon that tracks public quota reset announcements for **OpenAI Codex** and **Google Gemini (Antigravity)**.

<br>

<img src="docs/preview.png" alt="quota-watch live macOS Liquid Glass preview" width="100%" />

<sub>Captured directly from native macOS 27 <code>NSGlassEffectView</code> rendering real public announcement data</sub>

</div>

---

## Features

- **Dual-Provider Switcher**: Top-left `[ Codex | Gemini ]` pill switcher. When the *inactive* provider gets a new announcement, its icon glows and pulses until you switch over; the active provider stays calm.
- **Week & Month Views**: `273 × 210 pt` compact week view and `273 × 322 pt` expanded month view with a smooth 120Hz top-pinned animation.
- **Thoughtful Calendar Behavior**:
  - **Today anchored at slot 2**: Weekday headers rotate automatically so *Today* always sits in the second column from the left (e.g., on Thursday Dec 31: `Wed Thu Fri Sat Sun Mon Tue` → `30 [31] 1 2 3 4 5`) across both the floating app and all calendar widgets.
  - Clicking an adjacent-month gray day in month view highlights it in place without unexpectedly jumping months.
  - Clicking either the **Today** (`今天`) button or today's date cell returns straight to today's home view (next reset headline).
  - Click **Records** (`记录`) in the top-right to inspect today's records, or click **`−`** to immediately hide the floating window back to the menu bar.
- **Liquid Glass Aesthetics**: Uses `NSGlassEffectView` on macOS 26+ (guarded `_variant = 11` glossy bubble lens with a `22%` black tint on macOS 27, falling back cleanly to public `.clear` when unsupported), layered above an `18%` black contrast underlay (`36%` with **Darker Backdrop** enabled). SwiftUI content renders cleanly above the glass layer without refraction distortion.
- **Color Legend**:
  - **Codex**: glacial blue 6-petal mark = automatic reset, champagne gold 6-petal mark = banked reset card.
  - **Gemini**: soft iris 4-point star = bonus reset, outlined star = optional limit/cache update (toggleable in settings).
- **Menu Bar & Floating Window**: Launches as a lightweight menu bar icon by default (so it won't clutter your desktop alongside native widgets). Left-click the icon to peek the full calendar for 12 seconds (click again to hide); right-click to open settings (**Show Desktop Window**, Gemini limit toggle, darker backdrop, lock position, launch at login, reset position, manual refresh, quit).

## Architecture

- `Core/calendar.rs`, `Core/lib.rs`, `Core/Calendar.h` — Dependency-free Rust static library handling UTC+8 civil calendar math, month grids, public HTML payload extraction (`initial-summary` & `gr-data`), normalization, deduplication, sorting, wakeup scheduling, and C ABI bridging.
- `Sources/BrandMarks.swift` — Vector Codex / Gemini marks and unread-pulsing 2-logo header switcher.
- `Sources/Clock.swift`, `Sources/Notices.swift`, `Sources/Storage.swift` — Calendar state machine, dual-provider models, and independent local JSON caches (`state.json`, `gemini.json`, `position.json`).
- `Sources/Widget.swift`, `Sources/Renderer.swift`, `Sources/Panels.swift`, `Sources/Canvas.swift`, `Sources/Controller.swift` — AppKit borderless desktop panel, Liquid Glass container, SwiftUI views, miniature calendar leaf renderer, and refresh/login-item controller.
- `WidgetExtension/`, `QuotaWatch.xcodeproj` — Optional native macOS 14+ WidgetKit extension with **4 interactive desktop widgets**: `S3` (`systemSmall` 1×1 week strip), `M1` (`systemMedium` 2×1 dual side-by-side), `M2` (`systemMedium` 2×1 interactive switchable week calendar), and `L1` (`systemLarge` 2×2 full month calendar).

## Native Desktop Widgets (WidgetKit · macOS 14+)

<div align="center">
<img src="docs/widgets-preview.png" alt="quota-watch 4 native WidgetKit widgets preview" width="100%" />
<sub>S3 Small Week (on-widget pill + unread dot) · M1 Dual Medium (headline / recent) · M2 Switchable Week Medium · L1 Full Month Large (2×2)</sub>
</div>

<br>

### Announcement Scenarios (Banked Reset Card / Future Auto Reset)

<div align="center">
<img src="docs/scenarios-preview.png" alt="quota-watch banked reset card and 10-day auto reset scenarios" width="100%" />
<sub>Top: tomorrow's Codex banked reset card (champagne gold theme & mini leaf) · Bottom: 10-day future auto reset (compact slots show <code>1/10 08:00 前</code> with zero truncation)</sub>
</div>

<br>

- **4 Interactive Widgets** (all controls run in-place via `AppIntent` with `openAppWhenRun = false`; S3 / M2 / L1 all include an on-widget **`[ Codex | Gemini ]`** switcher pill with static unread highlight & dot when the inactive side updates, since WidgetKit forbids infinite flashing animations):
  - **S3 (`systemSmall` 1×1)**: Tap the top-left pill to switch Codex / Gemini, tap any day to inspect its record, or tap `↻` to refresh.
  - **M1 (`systemMedium` 2×1)**: Codex and Gemini side by side; tap either pane to toggle between headline and the 2 most recent records; shows a secondary banked-card line when both announcements exist.
  - **M2 (`systemMedium` 2×1)**: Tap the top-left pill to switch Codex / Gemini, tap any day for its record, or tap `↻` to refresh.
  - **L1 (`systemLarge` 2×2)**: Full month calendar with provider toggle, `<`/`>` month navigation, **Today**, refresh, and per-day 2-row history.
- **Liquid Glass Note**:
  - In macOS **Default** widget style, Apple restricts third-party WidgetKit extensions to a frosted card backing (unlike built-in system widgets such as Clock). To switch all native widgets to transparent Liquid Glass, set **System Settings → Appearance → Icon & Widget Style → Clear**.
  - If you prefer the custom `_variant = 11` glossy Liquid Glass floating window in **Default** mode (with 120Hz expand/collapse transitions and zero 7-day re-signing), right-click the menu bar icon and enable **Show Desktop Window**.
- **Building & Signing**:
  - **Ad-hoc signed build (floating window only, no native WidgetKit widgets)**: Download `quota-watch-3.1.0-arm64-macOS.zip` from [**`v3.1.0` Release**](https://github.com/Ruaridh1014/quota-watch/releases/tag/v3.1.0), unzip it into `/Applications/` (zero personal certificates or Team IDs, no 7-day re-signing; starts in the menu bar — right-click the icon → **Show Desktop Window**). If Gatekeeper blocks first launch, allow it under **System Settings → Privacy & Security → Open Anyway**, or run:
    ```bash
    xattr -dr com.apple.quarantine "/Applications/AI 额度重置日历.app"
    ```
  - To enable native **Edit Widgets** desktop widgets:
    1. Open `QuotaWatch.xcodeproj` in Xcode (**no `DEVELOPMENT_TEAM` is committed**).
    2. Select your own **Personal Team** (a free Apple ID works) for both `QuotaWatch` and `QuotaWatchWidget` (if the Bundle ID is taken, append a suffix while keeping the extension prefix matching the host ID).
    3. Press **⌘R** once to register the extension and add widgets from your desktop. Free Personal Team signatures expire every 7 days.
    4. The extension only requests `app-sandbox` and `network.client` (no paid App Groups required).

## Privacy & Refresh Behavior

- **Codex**: Reads `id="initial-summary"` from `https://whenreset.cn/zh/`.
- **Gemini / Antigravity**: Reads `id="gr-data"` from `https://www.geminireset.net/`.
- No JavaScript execution, no HTTP redirects, no cookies, no credentials, and no account sign-in.
- Local storage stays exclusively in `~/Library/Application Support/CodexResetCalendar/` (`state.json`, `gemini.json`, `position.json`).
- Refreshes at `:00`, `:15`, `:30`, `:45` (**UTC+8**) using `ETag` / `If-None-Match` (`304`) conditional requests, `User-Agent: quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`, and a 5-minute manual refresh cooldown; keeps the last cached data when offline.

> Note: The UI is currently in Simplified Chinese, and all dates and times are fixed to **UTC+8 (Beijing Time)** regardless of the host system time zone.

## Build & Test

Requires Apple Silicon macOS with **Rust**, **Cargo**, **Swift 6**, and **macOS SDK 26/27**. No third-party Cargo crates or Swift packages are required.

```bash
./test.command    # Run Rust unit tests (6), Swift integration tests (425 assertions), and generate 14 preview PNGs
./build.command   # Build and ad-hoc sign build/AI 额度重置日历.app
```

> Note: The open-source build uses Bundle ID `io.github.ruaridh1014.quota-watch`.

## Credits & Data Attribution

- **Codex reset announcements**: Sourced from [**Codex, when reset?**](https://whenreset.cn/zh/) (independent tracker, not affiliated with OpenAI; see its [data guide](https://whenreset.cn/data-guide.html)). Polled every 15 minutes with `ETag` / `If-None-Match` caching.
- **Gemini / Antigravity reset announcements**: Sourced from [**GeminiReset.net**](https://www.geminireset.net/) (independent tracker, not affiliated with Google; see its [Terms of Service](https://www.geminireset.net/terms-of-service/) and [API docs](https://www.geminireset.net/developers/)). Original content from GeminiReset.net is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); verbatim social media quotes remain the copyright of their original authors.
- `quota-watch` is an independent, unofficial viewer and is **not** affiliated with, endorsed by, or sponsored by OpenAI or Google. Data is provided as-is from upstream public pages and may be delayed or incomplete.
- **OpenAI / Codex** and **Google / Gemini / Antigravity** are trademarks of their respective owners.

## License

The source code of `quota-watch` is licensed under the [MIT License](LICENSE) © 2026 Ruaridh1014. This license applies **only to this repository's source code** and does **not** cover third-party data, upstream websites, or original social media posts.
