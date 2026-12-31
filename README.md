# quota-watch (AI 额度重置日历)

A lightweight native macOS desktop widget (SwiftUI + AppKit + Rust core) that tracks public quota reset announcements for **OpenAI Codex** and **Google Gemini (Antigravity)**.

Apple Silicon 原生桌面玻璃日历小组件（SwiftUI + AppKit + Rust 核心），同时追踪 **OpenAI Codex** 与 **Google Gemini（Antigravity）** 的公开额度重置公告。

---

## Features / 功能亮点

- **Dual-Provider Switcher / 双源切换**：Top-left `[ Codex | Gemini ]` pill switcher. When the *inactive* provider receives a new announcement, its icon glows and pulses until you switch to it; the active provider stays calm.
- **Compact & Expanded Calendar / 周历与月历**：`273 × 210 pt` week view and `273 × 322 pt` month view with a smooth 120Hz top-pinned animation. Clicking an adjacent-month gray day in month view highlights it in place without jumping months. Clicking either the **今天** button or today's date cell jumps back to today's home view; click **记录** to inspect today's records.
- **Visual Design / 玻璃视觉**：Uses `NSGlassEffectView` on macOS 26+ (guarded `_variant = 11` glossy bubble lens with a `22%` black tint on macOS 27, falling back cleanly to public `.clear` when unavailable), layered over an `18%` black contrast underlay (`36%` when **加深背景** is enabled) with SwiftUI content rendered cleanly above the glass lens.
- **Color Legend / 图标说明**：
  - Codex: glacial blue 6-petal mark = automatic reset (`自动重置`), champagne gold 6-petal mark = banked reset card (`重置卡`).
  - Gemini: soft iris 4-point star = bonus reset (`福利重置`), outlined star = optional limit/cache update (`额度调整`, toggleable in settings).
- **Menu Bar & Settings / 菜单栏与设置**：Click the menu bar icon to bring the widget forward for 12 seconds; right-click the widget or menu bar icon to open settings (Gemini limit toggle, darker backdrop, lock position, launch at login, reset position, manual refresh, quit).

## Architecture / 实现结构

- `Core/calendar.rs`, `Core/lib.rs`, `Core/Calendar.h` — Dependency-free Rust static library handling UTC+8 civil calendar math, month grids, public HTML payload extraction (`initial-summary` & `gr-data`), normalization, deduplication, sorting, wakeup scheduling, and C ABI bridging.
- `Sources/BrandMarks.swift` — Vector Codex / Gemini marks and unread-pulsing 2-logo header switcher.
- `Sources/Clock.swift`, `Sources/Notices.swift`, `Sources/Storage.swift` — Calendar state machine, dual-provider models, and independent local JSON caches (`state.json`, `gemini.json`, `position.json`).
- `Sources/Widget.swift`, `Sources/Renderer.swift`, `Sources/Panels.swift`, `Sources/Canvas.swift`, `Sources/Controller.swift` — AppKit borderless desktop panel, Liquid Glass container, SwiftUI views, miniature calendar leaf renderer, and refresh/login-item controller.

## Privacy & Data Sources / 公开来源与隐私

- **Codex**: `https://whenreset.cn/zh/` (`id="initial-summary"`).
- **Gemini / Antigravity**: `https://www.geminireset.net/` (`id="gr-data"`).
- No JavaScript execution, no HTTP redirects, no cookies, no credentials, and no account sign-in.
- Local storage stays exclusively in `~/Library/Application Support/CodexResetCalendar/` (`state.json`, `gemini.json`, `position.json`).
- Refreshes at `:00`, `:15`, `:30`, `:45` (UTC+8) with `ETag` / `If-None-Match` (`304`) conditional requests, a `User-Agent` identifying `quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`, and a 5-minute manual refresh cooldown; keeps the last cached data when offline.

> Note: The UI is currently in Simplified Chinese and times are displayed in UTC+8 (Beijing Time).

## Build & Test / 构建与测试

Requires Apple Silicon macOS with **Rust**, **Cargo**, **Swift 6**, and **macOS SDK 26/27**.

```bash
./test.command    # Run Rust unit tests (6), Swift integration tests (424 assertions), and generate 14 preview PNGs
./build.command   # Build and ad-hoc sign build/AI 额度重置日历.app
```

> Note: `build/` outputs an ad-hoc signed `.app` (`io.github.ruaridh1014.quota-watch`). No third-party Cargo crates or Swift packages are required.

## Credits & Data Attribution / 数据来源署名与免责声明

- **Codex reset announcements**: Data sourced from [**Codex, when reset?**](https://whenreset.cn/zh/) (independent tracker, not affiliated with OpenAI; see its [data guide](https://whenreset.cn/data-guide.html)). Requests run every 15 minutes with `ETag` / `If-None-Match` caching.
- **Gemini / Antigravity reset announcements**: Data sourced from [**GeminiReset.net**](https://www.geminireset.net/) (independent tracker, not affiliated with Google; see its [Terms of Service](https://www.geminireset.net/terms-of-service/) and [API docs](https://www.geminireset.net/developers/)). Original content from GeminiReset.net is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); verbatim social media quotes remain the copyright of their original authors.
- `quota-watch` is an independent, unofficial viewer and is **not** affiliated with, endorsed by, or sponsored by OpenAI or Google. Data is provided as-is from upstream public pages and may be delayed or incomplete.
- **OpenAI / Codex** and **Google / Gemini / Antigravity** are trademarks of their respective owners.

## License

The source code of `quota-watch` is licensed under the [MIT License](LICENSE) © 2026 Ruaridh1014. This license applies **only to this repository's source code** and does **not** cover third-party data, upstream websites, or original social media posts.
