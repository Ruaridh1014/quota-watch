<div align="center">

# quota-watch · 额度重置日历

**简体中文** | [English](README.en.md)

轻量级 macOS Apple Silicon 桌面玻璃小组件（SwiftUI + AppKit + Rust 核心），实时追踪 **OpenAI Codex**（自动重置 + 发重置卡）与 **Google Antigravity**（自动重置）的公开额度重置公告。

<br>

<img src="docs/preview.png" alt="quota-watch 实机效果图" width="100%" />

<sub>基于真实 SwiftUI 视图、公开公告数据与新液态玻璃图标渲染</sub>

</div>

---

## 功能亮点

- **双源互补，只看真正的重置与发重置卡**：
  - **Codex**：冰银蓝六瓣结 = 自动重置，香槟金六瓣结 = 发重置卡（Banked Reset）。历史账本取自 `whenreset.cn`（人工复核无误报）；当主源未填具体时间或确认滞后时，自动融合 `codex-reset.com/api/forecast` 实时预告窗口（如 **`明天 16:00 前`**）与已确认的 `last_reset_at`。
  - **Antigravity**：柔雾紫四角星 = 自动重置（仅保留真实重置公告，已过滤提额/效率调整）。主源取自 `geminireset.net`，并用 `geminireset.app/api/v1/latest` 作为实时副源（60 秒内重复公告自动去重）。
- **套餐条件与主动操作标注**：
  - 当上游结构化字段注明限制时，预告与记录标题旁以小字显示 **`(仅Plus)`**、**`(Plus以上)`**、**`(Go以上)`**、**`(Pro以上)`**、**`(Pro 500)`**、**`(Business)`**、**`(付费套餐)`** 等；无限制或未注明时不显示。
  - 若某次非重置卡事件需要用户主动操作，历史记录不再笼统写「已重置」，而是直接标注操作（如 Antigravity 圣诞帽重置显示 **`06:51   点帽子重置`**）；Codex 发重置卡保持「已发卡」。
- **双源切换**：左上角 `[ Codex | ✦ ]` / `[ ❀ | Antigravity ]` 双源胶囊（宽度充裕时内联显示当前品牌名，窄屏自动收起为双图标）一键切换。**另一侧**收到新重置公告时会自动高亮闪烁并显示提示点；当前正在查看的一侧不会闪烁。
- **周历 / 月历自适应宽度（对齐双桌面小组件 + 缝隙）**：周历高度保持 `210 pt`、月历保持 `322 pt`；宽度**不写死**，自动读取当前屏幕上的 macOS 桌面小组件尺寸与间距（例如标准双小号 `164 × 2 + 16 = 344 pt`），在切屏、改分辨率或跨屏拖拽时实时联动；无小组件或极小屏下按屏幕宽度安全收缩（最低 `260 pt`），绝不占半屏。
- **自然的日历交互**：
  - **「今天」固定在左二位置**：星期表头与日期自动随当天滚动（例如周四今天为 `三 四 五 六 日 一 二` → `30 [31] 1 2 3 4 5`），始终一眼聚焦「昨天 / 今天 / 未来 5 天」；
  - **历史记录归档准确**：早于今天的往期日期（含无具体时刻的历史发卡）统一显示 **`已重置`** / **`已发卡`**，不再出现「发卡预告」；
  - 月视图点击月初/月末的灰色跨月日期时原地高亮查看记录，**不会突然跳月**；
  - 点击工具栏「**今天**」按钮或日历里的今天日期，效果统一为**回到当月/当周首页**。
- **统一视觉、系统小手与流畅动画**：
  - 全部可交互按钮、日期格、切换胶囊与设置行悬停自动切换为 macOS 原生**小手指针**（`NSCursor.pointingHand`），后台非激活面板同样生效，隐藏时绝不抢占其他应用光标；禁用态保持普通箭头，拖拽区保持抓手；
  - 顶部按钮（`记录`、`…`、`−`、`<`、`×`）统一为 `24pt` 高毛玻璃圆/胶囊样式，强化深色文字与投影对比度（浅色壁纸同样清晰）；
  - 启用 macOS 26+ 原生 `NSGlassEffectView`（macOS 27 下采用受保护的 `_variant = 11` 泡泡玻璃并缓存/柔化上下高光反射层）；**全应用按钮与卡片**（双源切换、`记录`、`…`、`−`、`展开`、`今天`、悬停 `< >`、提示胶囊、设置页全部磁贴与退出页按钮）统一接入原生 **`.glassEffect(.clear.interactive())` + `GlassEffectContainer`**，macOS 13–15 自动回退到上下高光玻璃描边；
  - **控制中心式 Bento 玻璃设置页**：顶部 3 等分快捷开关磁贴（`加深背景`、`锁定位置`、`登录自启`，带微状态圆点）；中部对称动作卡片（`移回右上角`、`立即刷新 / 下次 HH:MM`）与简洁的 `退出` 卡片 / 居中 `退出日历` 胶囊；底部居中图例胶囊（`自动 · 发重置卡 · Antigravity · 每隔15分钟`，窄屏自动等比缩放）。
  - **低开销动画与交互打磨**：展开/收起匹配显示器刷新率并跳过同像素高度重排，未读闪烁随卸载彻底销毁，快速显隐自动接续当前过渡帧，设置/退出页标题栏右侧空白也可拖动。
- **菜单栏、右键菜单与全新图标**：采用「日历成环」烟熏液态玻璃应用图标（日历外框一笔收束为顺时针重置箭头，配往期/今天/预告三点）与同款矢量模板菜单栏图标；不设自动消失定时器，左键单击菜单栏图标平滑弹出 / 收起悬浮窗（点右上角 **`−`** 也会按苹果风格缩小收起至菜单栏），右键菜单栏图标显示精简菜单：**`设置`** / **`显示日历`** / 分隔线 / **`退出`**。

## 下载与安装

前往 [**`v3.5.1` Release**](https://github.com/Ruaridh1014/quota-watch/releases/tag/v3.5.1) 下载 **`quota-watch-3.5.1-arm64-macOS.dmg`**（Apple Silicon / `arm64`，macOS 13+；macOS 26+ 支持高透液态玻璃），打开后将 `额度重置日历.app` 拖入 `Applications` 即可安装。

- 安装包使用**临时签名（ad-hoc）**，不含任何个人证书或 Team ID，**无需 7 天续签**。
- 首次打开若提示“无法验证开发者”，请在 **系统设置 → 隐私与安全性 → 仍要打开** 放行，或执行：
  ```bash
  xattr -dr com.apple.quarantine "/Applications/额度重置日历.app"
  ```
- 启动后可点顶部菜单栏日历图标弹出 / 收起悬浮窗，点窗口右上角 **`−`** 最小化隐藏回菜单栏。

## 实现结构

- `Core/calendar.rs`、`Core/lib.rs`、`Core/Calendar.h` — 零第三方依赖的 Rust 静态库，负责北京时间（`UTC+8`）日历计算、整月网格、公开 HTML 数据提取（`initial-summary` 与 `gr-data`）、分类去重排序、历史归档文案、定时唤醒时机与 C ABI 接口。
- `Sources/BrandMarks.swift` — 矢量 Codex / Antigravity Logo 与左上角双源闪烁切换胶囊。
- `Sources/Clock.swift`、`Sources/Notices.swift`、`Sources/Storage.swift` — 日历状态机、双源融合模型（`CodexForecast`、`AntigravityBackup`、`PlanCondition`、`ResetAction`）与独立本地缓存（`state.json`、`gemini.json`、`position.json`）。
- `Sources/Widget.swift`、`Sources/Renderer.swift`、`Sources/Panels.swift`、`Sources/Canvas.swift`、`Sources/Controller.swift` — AppKit 无边框桌面面板、高光柔化玻璃容器、最小化/弹出动画、系统小手指针区域、SwiftUI 视图、分组玻璃设置页、迷你日历叶绘制与刷新/自启控制器。

## 隐私与刷新机制

- **Codex**：主源读取 `https://whenreset.cn/zh/`（`id="initial-summary"`），预告兜底读取 `https://codex-reset.com/api/forecast`（JSON）。
- **Antigravity**：主源读取 `https://www.geminireset.net/`（`id="gr-data"`，跳过 `limit` 调整），实时副源读取 `https://geminireset.app/api/v1/latest`（JSON，仅 `quota_reset`）。
- 不执行网页脚本，不跟随重定向，不发送 Cookie，无需任何账号或凭据；副源临时失败时静默保留缓存，不影响主源。
- 数据仅保存在本机 `~/Library/Application Support/CodexResetCalendar/`（`state.json`、`gemini.json`、`position.json`）。
- 按 **UTC+8（北京时间）** 每小时 `:00`、`:15`、`:30`、`:45` 定时刷新，主源附带 `ETag` / `If-None-Match`（`304`）条件请求，请求头标识 `quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`，手动刷新冷却 5 分钟；离线时保留上次成功缓存。

> 说明：当前界面为简体中文，所有日期与时刻固定按 **UTC+8（北京时间）** 计算与显示，不随系统时区变化。

## 构建与测试

环境要求：Apple Silicon Mac，已安装 **Rust**、**Cargo**、**Swift 6** 与 **macOS SDK 26/27**（零第三方包依赖）。

```bash
./test.command    # 运行 Rust 单元测试（7 项）、Swift 集成测试（489 项断言）并生成 14 张排版样图
./build.command   # 构建并临时签名 build/额度重置日历.app
```

> 说明：开源版默认 Bundle ID 为 `io.github.ruaridh1014.quota-watch`。

## 数据来源署名与免责声明

- **Codex 历史与公告**：主源来自 [**Codex, when reset?**](https://whenreset.cn/zh/)（独立追踪项目，详见其 [数据与订阅说明](https://whenreset.cn/data-guide.html)）；无具体时刻时的预告窗口兜底来自 [**Codex Reset**](https://codex-reset.com/)（`/api/forecast`）。
- **Antigravity 重置公告**：主源来自 [**GeminiReset.net**](https://www.geminireset.net/)（原创内容采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 许可，详见其 [Terms of Service](https://www.geminireset.net/terms-of-service/) 与 [API 文档](https://www.geminireset.net/developers/)）；实时副源来自 [**geminireset.app**](https://geminireset.app/)（`/api/v1/latest`）。
- `quota-watch` 为独立非官方桌面查看工具，与 OpenAI 或 Google 无任何隶属、背书或合作关系；数据按上游公开页面原样展示，可能存在延迟或遗漏。
- **OpenAI / Codex** 与 **Google / Gemini / Antigravity** 为各自所有者的商标。

## 开源协议

本项目源码采用 [MIT License](LICENSE) © 2026 Ruaridh1014。该协议**仅适用于本仓库源代码**，不覆盖第三方数据、上游网站内容或原始社交媒体帖文。
