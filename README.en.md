<div align="center">

# quota-watch · Quota Reset Calendar

[简体中文](README.md) | **English**

A lightweight native macOS desktop glass widget (SwiftUI + AppKit + Rust core) for tracking public quota reset announcements from **OpenAI Codex** (auto resets & banked reset cards) and **Google Antigravity** (auto resets only).

<br>

<img src="docs/preview.png" alt="quota-watch live macOS Liquid Glass preview" width="100%" />

<sub>Rendered from real SwiftUI views, live public announcement feeds, and the new Liquid Glass icon</sub>

</div>

---

## Features

- **Dual-Source Tracking (Resets & Banked Cards Only)**:
  - **Codex**: glacial blue 6-petal mark = auto reset (`自动重置`), champagne gold 6-petal mark = banked reset card (`发重置卡`). Curated ledger comes from `whenreset.cn`; when no exact deadline is provided or confirmation lags behind there, it automatically blends in the live forecast window (e.g., **`明天 16:00 前`**) and confirmed `last_reset_at` from `codex-reset.com/api/forecast`.
  - **Antigravity**: soft purple 4-point star = auto reset (`自动重置`, filtering out limit/efficiency posts). Primary ledger comes from `geminireset.net`, backed by `geminireset.app/api/v1/latest` with 60-second deduplication.
- **Tier Conditions & Manual-Action Labels**:
  - Shows subtle small labels like **`(仅Plus)`**, **`(Plus以上)`**, **`(Go以上)`**, **`(Pro以上)`**, **`(Pro 500)`**, **`(Business)`**, or **`(付费套餐)`** next to headline/record titles whenever upstream structured fields specify a restriction; omitted otherwise.
  - Non-card resets that required active user action display the action directly instead of generic `已重置` (e.g., Antigravity's holiday reset shows **`06:51   点帽子重置`**). Codex banked reset cards stay `已发卡`.
- **Dual-Provider Switcher**: Top-left `[ Codex | ✦ ]` / `[ ❀ | Antigravity ]` pill switcher (inline active brand label when width permits, collapsing cleanly to dual icons on narrow screens). When the *inactive* provider gets a new reset announcement, its icon glows and pulses until you switch over; the active provider stays calm.
- **Adaptive Desktop-Widget Width & Week/Month Views**: Keeps heights fixed at `210 pt` (week) and `322 pt` (month) while dynamically measuring your current screen's live macOS desktop widgets (`2 × Small + horizontal gap`, e.g., `344 pt` on standard displays) with zero extra permissions. Updates automatically on display/resolution changes or cross-monitor drags, and scales down safely on compact screens (floor `260 pt`) when no widgets are placed.
- **Thoughtful Calendar Behavior**:
  - **Today anchored at slot 2**: Weekday headers rotate automatically so *Today* always sits in the second column from the left (e.g., on Thursday Dec 31: `Wed Thu Fri Sat Sun Mon Tue` → `30 [31] 1 2 3 4 5`).
  - **Clean past-day wording**: Past dates (including undated historical cards) read **`已重置`** / **`已发卡`** instead of future preview text.
  - Clicking an adjacent-month gray day highlights it in place without jumping months; clicking **Today** (`今天`) or today's cell returns straight to the home view.
- **Refined Liquid Glass UI, Pointing Hand & Smooth Motion**:
  - All interactive buttons, day cells, switcher pills, and settings rows automatically show the macOS **pointing-hand cursor** (`NSCursor.pointingHand`), including on the non-activating panel without ever hijacking the cursor when hidden; reverting cleanly on disabled states and drag regions.
  - Unified `24pt` frosted pill/circle header controls (`记录`, `…`, `−`, `<`, `×`) with boosted dark-glass legibility over bright wallpapers.
  - Uses native `NSGlassEffectView` on macOS 26+ (guarded `_variant = 11` bubble lens on macOS 27 with a cached, softened satin rim), and **native SwiftUI `.glassEffect(.clear.interactive())` + `GlassEffectContainer`** across *every* button and tile (switcher, `记录`, `…`, `−`, `展开`, `今天`, hover arrows, toast, settings Bento tiles, and exit actions), falling back cleanly on macOS 13–15;
  - **Control Center Bento Settings Page**: 3 equal quick-toggle glass tiles (`加深背景`, `锁定位置`, `登录自启`) with subtle status dots, balanced action cards (`移回右上角`, `立即刷新 / 下次 HH:MM`), compact `退出` / centered `退出日历` pill, and a centered legend capsule (`自动 · 发重置卡 · Antigravity · 每隔15分钟`, scaling gracefully on compact widths).
  - **Low-overhead animations & polish**: Span morph matches display refresh rate and skips duplicate pixel-height relayouts, unread pulsing unmounts cleanly to prevent stuck loops, rapid show/hide transitions resume from the live presentation transform, and empty right-side title-bar space in Settings/Exit is draggable.
- **Refined Menu Bar, Context Menu & Liquid Glass Icon**: Features the minimalist smoked-glass "Calendar-Ring" app icon (a single-stroke calendar outline curling into a clockwise reset arrow with three forecast dots) and a matching monochrome template menu bar icon. Left-click toggles the widget smoothly with no auto-hide (click **`−`** in the header to minimize back toward the menu bar); right-click opens a clean native menu with **`设置`** (Settings), **`显示日历`** (Show Calendar), a separator line, and **`退出`** (Quit).

## Download & Install

Download **`quota-watch-3.5.1-arm64-macOS.dmg`** from [**`v3.5.1` Release**](https://github.com/Ruaridh1014/quota-watch/releases/tag/v3.5.1) (Apple Silicon / `arm64`, macOS 13+; Liquid Glass on macOS 26+), open the disk image, and drag `额度重置日历.app` into `Applications`.

- The prebuilt bundle is **ad-hoc signed** with zero personal certificates or Team IDs — **no 7-day re-signing required**.
- If Gatekeeper blocks first launch, allow it under **System Settings → Privacy & Security → Open Anyway**, or run:
  ```bash
  xattr -dr com.apple.quarantine "/Applications/额度重置日历.app"
  ```
- Click the menu bar calendar icon to toggle the widget, or click **`−`** in the widget header to minimize it back to the menu bar.

## Architecture

- `Core/calendar.rs`, `Core/lib.rs`, `Core/Calendar.h` — Zero-dependency Rust static library handling UTC+8 calendar math, full month grids, bounded public HTML extraction (`initial-summary` and `gr-data`), deduplication/sorting, past-date archival wording, wakeup scheduling, and the C ABI.
- `Sources/BrandMarks.swift` — Vector Codex / Antigravity logos and the animated dual-provider pill switcher.
- `Sources/Clock.swift`, `Sources/Notices.swift`, `Sources/Storage.swift` — Calendar state machine, dual-source models (`CodexForecast`, `AntigravityBackup`, `PlanCondition`, `ResetAction`), and local JSON caching (`state.json`, `gemini.json`, `position.json`).
- `Sources/Widget.swift`, `Sources/Renderer.swift`, `Sources/Panels.swift`, `Sources/Canvas.swift`, `Sources/Controller.swift` — Borderless AppKit panel, rim-softened glass backdrop, minimize/present animations, pointing-hand cursor regions, SwiftUI views, grouped glass settings page, mini calendar leaf drawing, and refresh / login-item controller.

## Privacy & Refresh Behavior

- **Codex**: Primary ledger from `https://whenreset.cn/zh/` (`id="initial-summary"`); fallback forecast window from `https://codex-reset.com/api/forecast` (JSON).
- **Antigravity**: Primary ledger from `https://www.geminireset.net/` (`id="gr-data"`, skipping `limit` posts); real-time latest backup from `https://geminireset.app/api/v1/latest` (JSON, `quota_reset` only).
- No JavaScript execution, no HTTP redirects, no cookies, no credentials, and no account sign-in; secondary endpoint failures degrade silently without blocking the primary source.
- Local storage stays exclusively in `~/Library/Application Support/CodexResetCalendar/` (`state.json`, `gemini.json`, `position.json`).
- Refreshes at `:00`, `:15`, `:30`, `:45` (**UTC+8**) with `ETag` / `If-None-Match` (`304`) conditional requests on primary feeds, `User-Agent: quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`, and a 5-minute manual refresh cooldown.

> Note: The UI is currently in Simplified Chinese, and all dates and times are fixed to **UTC+8 (Beijing Time)** regardless of the host system time zone.

## Build & Test

Requires Apple Silicon macOS with **Rust**, **Cargo**, **Swift 6**, and **macOS SDK 26/27**. No third-party Cargo crates or Swift packages are required.

```bash
./test.command    # Run Rust unit tests (7), Swift integration tests (489 assertions), and generate 14 preview PNGs
./build.command   # Build and ad-hoc sign build/额度重置日历.app
```

> Note: The open-source build uses Bundle ID `io.github.ruaridh1014.quota-watch`.

## Credits & Data Attribution

- **Codex reset announcements**: Primary ledger from [**Codex, when reset?**](https://whenreset.cn/zh/) (see its [data guide](https://whenreset.cn/data-guide.html)); missing-deadline forecast fallback from [**Codex Reset**](https://codex-reset.com/) (`/api/forecast`).
- **Antigravity reset announcements**: Primary ledger from [**GeminiReset.net**](https://www.geminireset.net/) (original content under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); see its [Terms of Service](https://www.geminireset.net/terms-of-service/) and [API docs](https://www.geminireset.net/developers/)); real-time latest backup from [**geminireset.app**](https://geminireset.app/) (`/api/v1/latest`).
- `quota-watch` is an independent, unofficial viewer and is **not** affiliated with, endorsed by, or sponsored by OpenAI or Google. Data is provided as-is from upstream public pages and may be delayed or incomplete.
- **OpenAI / Codex** and **Google / Gemini / Antigravity** are trademarks of their respective owners.

## License

The source code of `quota-watch` is licensed under the [MIT License](LICENSE) © 2026 Ruaridh1014. This license applies **only to this repository's source code** and does **not** cover third-party data, upstream websites, or original social media posts.
