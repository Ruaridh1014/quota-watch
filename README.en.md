<div align="center">

# quota-watch · AI Quota Reset Calendar

[简体中文](README.md) | **English**

A lightweight native macOS desktop glass widget (SwiftUI + AppKit + Rust core) for tracking public quota reset announcements from **OpenAI Codex** (auto resets & banked reset cards) and **Google Gemini (Antigravity)** (bonus resets only).

<br>

<img src="docs/preview.png" alt="quota-watch live macOS Liquid Glass preview" width="100%" />

<sub>Captured on macOS 27 using native <code>NSGlassEffectView</code> and live public announcement feeds</sub>

</div>

---

## Features

- **Resets & Banked Cards Only**:
  - **Codex**: glacial blue 6-petal mark = automatic reset, champagne gold 6-petal mark = banked reset card.
  - **Gemini**: soft purple 4-point star = official bonus reset (e.g., surprise holiday resets). Limit/efficiency adjustment posts (`kind: "limit"`) are filtered out completely.
- **Dual-Provider Switcher**: Top-left `[ Codex | Gemini ]` pill switcher. When the *inactive* provider gets a new reset announcement, its icon glows and pulses until you switch over; the active provider stays calm.
- **Week & Month Views**: `273 × 210 pt` compact week view and `273 × 322 pt` expanded month view with a smooth 120Hz top-pinned animation.
- **Thoughtful Calendar Behavior**:
  - **Today anchored at slot 2**: Weekday headers rotate automatically so *Today* always sits in the second column from the left (e.g., on Thursday Dec 31: `Wed Thu Fri Sat Sun Mon Tue` → `30 [31] 1 2 3 4 5`), keeping yesterday, today, and the next 5 days in view.
  - **Clean past-day wording**: Past dates (including undated historical cards) always read **`已重置`** / **`已发卡`** instead of showing future preview wording.
  - Clicking an adjacent-month gray day in month view highlights it in place without unexpectedly jumping months.
  - Clicking either the **Today** (`今天`) button or today's date cell returns straight to today's home view.
- **Refined Liquid Glass UI & Native Motion**:
  - Unified `24pt` frosted pill/circle header controls (`记录`, `…`, `−`, `<`, `×`).
  - Uses `NSGlassEffectView` on macOS 26+ (guarded `_variant = 11` bubble lens on macOS 27 with its harsh top/bottom specular rim layer softened to a satin sheen, falling back cleanly to public `.clear`), layered above an `18%` black contrast underlay (`36%` with **Darker Backdrop**).
  - **Inset Grouped Settings Page**: Redesign inspired by macOS System Settings with translucent grouped cards, muted tonal icon badges, status pill (`下次 HH:MM`), and 6 crisp items.
- **Manual Menu Bar Toggle (No Auto-Hide)**: Left-click the menu bar calendar icon to smoothly show or hide the widget — it stays open until you click again or press **`−`**, minimizing cleanly toward the menu bar icon with native spring/ease-in motion (honoring Reduce Motion). Right-click the menu bar icon to open Settings directly.

## Download & Install

Download `quota-watch-3.2.0-arm64-macOS.zip` from [**`v3.2.0` Release**](https://github.com/Ruaridh1014/quota-watch/releases/tag/v3.2.0) (Apple Silicon / `arm64`, macOS 13+; Liquid Glass on macOS 26+) and move `AI 额度重置日历.app` into `/Applications/`.

- The prebuilt bundle is **ad-hoc signed** with zero personal certificates or Team IDs — **no 7-day re-signing required**.
- If Gatekeeper blocks first launch, allow it under **System Settings → Privacy & Security → Open Anyway**, or run:
  ```bash
  xattr -dr com.apple.quarantine "/Applications/AI 额度重置日历.app"
  ```
- Click the menu bar calendar icon to toggle the widget, or click **`−`** in the widget header to minimize it back to the menu bar.

## Architecture

- `Core/calendar.rs`, `Core/lib.rs`, `Core/Calendar.h` — Zero-dependency Rust static library handling UTC+8 calendar math, full month grids, bounded public HTML extraction (`initial-summary` and `gr-data`), deduplication/sorting, past-date archival wording, wakeup scheduling, and the C ABI.
- `Sources/BrandMarks.swift` — Vector Codex / Gemini logos and the animated dual-provider pill switcher.
- `Sources/Clock.swift`, `Sources/Notices.swift`, `Sources/Storage.swift` — Calendar state machine, dual-provider models (filtering out Gemini `limit` announcements), and local JSON caching (`state.json`, `gemini.json`, `position.json`).
- `Sources/Widget.swift`, `Sources/Renderer.swift`, `Sources/Panels.swift`, `Sources/Canvas.swift`, `Sources/Controller.swift` — Borderless AppKit panel, rim-softened glass backdrop, minimize/present animations, SwiftUI views, grouped glass settings page, mini calendar leaf drawing, and refresh / login-item controller.

## Privacy & Refresh Behavior

- **Codex**: Reads `id="initial-summary"` from `https://whenreset.cn/zh/`.
- **Gemini / Antigravity**: Reads `id="gr-data"` from `https://www.geminireset.net/` (resets only; limit updates skipped).
- No JavaScript execution, no HTTP redirects, no cookies, no credentials, and no account sign-in.
- Local storage stays exclusively in `~/Library/Application Support/CodexResetCalendar/` (`state.json`, `gemini.json`, `position.json`).
- Refreshes at `:00`, `:15`, `:30`, `:45` (**UTC+8**) using `ETag` / `If-None-Match` (`304`) conditional requests, `User-Agent: quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`, and a 5-minute manual refresh cooldown; keeps the last cached data when offline.

> Note: The UI is currently in Simplified Chinese, and all dates and times are fixed to **UTC+8 (Beijing Time)** regardless of the host system time zone.

## Build & Test

Requires Apple Silicon macOS with **Rust**, **Cargo**, **Swift 6**, and **macOS SDK 26/27**. No third-party Cargo crates or Swift packages are required.

```bash
./test.command    # Run Rust unit tests (7), Swift integration tests (427 assertions), and generate 14 preview PNGs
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
