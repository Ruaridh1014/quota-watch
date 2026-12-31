<div align="center">

# quota-watch · AI 额度重置日历

**简体中文** | [English](README.en.md)

轻量级 macOS Apple Silicon 桌面玻璃小组件（SwiftUI + AppKit + Rust 核心），实时追踪 **OpenAI Codex**（自动重置 + 重置卡）与 **Google Gemini（Antigravity）**（福利重置）的公开额度重置公告。

<br>

<img src="docs/preview.png" alt="quota-watch 实机效果图" width="100%" />

<sub>基于 macOS 27 原生 <code>NSGlassEffectView</code> 与真实公开公告数据实机截图</sub>

</div>

---

## 功能亮点

- **只看真正的重置与重置卡**：
  - **Codex**：冰银蓝六瓣结 = 自动重置，香槟金六瓣结 = 重置卡（Banked Reset）。
  - **Gemini**：柔雾紫四角星 = 官方福利重置（如节日惊喜重置）；已过滤纯提额 / 额度调整类公告，不再产生无关干扰。
- **双源切换**：左上角 `[ Codex | Gemini ]` 双 Logo 胶囊一键切换。**另一侧**收到新重置公告时会自动高亮闪烁并显示提示点；当前正在查看的一侧不会闪烁。
- **周历 / 月历无缝切换**：周历 `273 × 210 pt`，月历 `273 × 322 pt`，采用顶部锚定的 120Hz 四次缓出动画。
- **自然的日历交互**：
  - **「今天」固定在左二位置**：星期表头与日期自动随当天滚动（例如周四今天为 `三 四 五 六 日 一 二` → `30 [31] 1 2 3 4 5`），始终一眼聚焦「昨天 / 今天 / 未来 5 天」；
  - **历史记录归档准确**：早于今天的往期日期（含无具体时刻的历史发卡）统一显示 **`已重置`** / **`已发卡`**，不再出现「发卡预告」；
  - 月视图点击月初/月末的灰色跨月日期时原地高亮查看记录，**不会突然跳月**；
  - 点击工具栏「**今天**」按钮或日历里的今天日期，效果统一为**回到当月/当周首页**。
- **统一视觉与原生动画**：
  - 顶部按钮（`记录`、`…`、`−`、` < `、`×`）全部统一为 `24pt` 高毛玻璃圆/胶囊样式；
  - 启用 macOS 26+ `NSGlassEffectView`（macOS 27 下采用受保护的 `_variant = 11` 泡泡玻璃并柔化上下高光反射层，不支持的系统自动回退公开 `.clear`）；下方默认垫 `18%` 黑色衬底，「加深背景」可提升至 `36%`；
  - **内嵌分组玻璃设置页**：采用类似 macOS 系统设置的圆角分组卡片、同色系微徽章图标与状态胶囊（共 6 项精简设置）。
- **菜单栏与手动显隐**：不设自动消失定时器，完全由你控制——左键单击菜单栏图标即可平滑弹出 / 收起悬浮窗（点右上角 **`−`** 也会按苹果风格缩小收起至菜单栏），右键菜单栏图标直达设置页。

## 下载与安装

前往 [**`v3.2.0` Release**](https://github.com/Ruaridh1014/quota-watch/releases/tag/v3.2.0) 下载 `quota-watch-3.2.0-arm64-macOS.zip`（Apple Silicon / `arm64`，macOS 13+；macOS 26+ 支持高透液态玻璃），解压后拖入 `/Applications/`。

- 安装包使用**临时签名（ad-hoc）**，不含任何个人证书或 Team ID，**无需 7 天续签**。
- 首次打开若提示“无法验证开发者”，请在 **系统设置 → 隐私与安全性 → 仍要打开** 放行，或执行：
  ```bash
  xattr -dr com.apple.quarantine "/Applications/AI 额度重置日历.app"
  ```
- 启动后可点顶部菜单栏日历图标弹出 / 收起悬浮窗，点窗口右上角 **`−`** 最小化隐藏回菜单栏。

## 实现结构

- `Core/calendar.rs`、`Core/lib.rs`、`Core/Calendar.h` — 零第三方依赖的 Rust 静态库，负责北京时间（`UTC+8`）日历计算、整月网格、公开 HTML 数据提取（`initial-summary` 与 `gr-data`）、分类去重排序、历史归档文案、定时唤醒时机与 C ABI 接口。
- `Sources/BrandMarks.swift` — 矢量 Codex / Gemini Logo 与左上角双源闪烁切换胶囊。
- `Sources/Clock.swift`、`Sources/Notices.swift`、`Sources/Storage.swift` — 日历状态机、双源数据模型（自动过滤 `limit` 调整公告）与独立本地缓存（`state.json`、`gemini.json`、`position.json`）。
- `Sources/Widget.swift`、`Sources/Renderer.swift`、`Sources/Panels.swift`、`Sources/Canvas.swift`、`Sources/Controller.swift` — AppKit 无边框桌面面板、高光柔化玻璃容器、最小化/弹出动画、SwiftUI 视图、分组玻璃设置页、迷你日历叶绘制与刷新/自启控制器。

## 隐私与刷新机制

- **Codex**：仅读取 `https://whenreset.cn/zh/` 中的 `id="initial-summary"`。
- **Gemini / Antigravity**：仅读取 `https://www.geminireset.net/` 中的 `id="gr-data"`（仅保留重置公告，跳过提额调整）。
- 不执行网页脚本，不跟随重定向，不发送 Cookie，无需任何账号或凭据。
- 数据仅保存在本机 `~/Library/Application Support/CodexResetCalendar/`（`state.json`、`gemini.json`、`position.json`）。
- 按 **UTC+8（北京时间）** 每小时 `:00`、`:15`、`:30`、`:45` 定时刷新，附带 `ETag` / `If-None-Match`（`304`）条件请求，请求头标识 `quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`，手动刷新冷却 5 分钟；离线时保留上次成功缓存。

> 说明：当前界面为简体中文，所有日期与时刻固定按 **UTC+8（北京时间）** 计算与显示，不随系统时区变化。

## 构建与测试

环境要求：Apple Silicon Mac，已安装 **Rust**、**Cargo**、**Swift 6** 与 **macOS SDK 26/27**（零第三方包依赖）。

```bash
./test.command    # 运行 Rust 单元测试（7 项）、Swift 集成测试（427 项断言）并生成 14 张排版样图
./build.command   # 构建并临时签名 build/AI 额度重置日历.app
```

> 说明：开源版默认 Bundle ID 为 `io.github.ruaridh1014.quota-watch`。

## 数据来源署名与免责声明

- **Codex 重置公告**：数据来自 [**Codex, when reset?**](https://whenreset.cn/zh/)（独立追踪项目，与 OpenAI 无隶属关系，详见其 [数据与订阅说明](https://whenreset.cn/data-guide.html)）。本程序每 15 分钟通过 `ETag` / `If-None-Match` 条件请求读取公开数据。
- **Gemini / Antigravity 重置公告**：数据来自 [**GeminiReset.net**](https://www.geminireset.net/)（独立追踪项目，与 Google 无隶属关系，详见其 [Terms of Service](https://www.geminireset.net/terms-of-service/) 与 [API 文档](https://www.geminireset.net/developers/)）。GeminiReset.net 原创内容采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 许可，原始社交媒体引述版权归原作者所有。
- `quota-watch` 为独立非官方桌面查看工具，与 OpenAI 或 Google 无任何隶属、背书或合作关系；数据按上游公开页面原样展示，可能存在延迟或遗漏。
- **OpenAI / Codex** 与 **Google / Gemini / Antigravity** 为各自所有者的商标。

## 开源协议

本项目源码采用 [MIT License](LICENSE) © 2026 Ruaridh1014。该协议**仅适用于本仓库源代码**，不覆盖第三方数据、上游网站内容或原始社交媒体帖文。
