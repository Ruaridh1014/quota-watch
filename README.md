<div align="center">

# quota-watch · AI 额度重置日历

**简体中文** | [English](README.en.md)

轻量级 macOS Apple Silicon 桌面玻璃小组件（SwiftUI + AppKit + Rust 核心），实时追踪 **OpenAI Codex** 与 **Google Gemini（Antigravity）** 的公开额度重置公告。

<br>

<img src="docs/preview.png" alt="quota-watch 实机效果图" width="100%" />

<sub>基于 macOS 27 原生 <code>NSGlassEffectView</code> 与真实公开公告数据实机截图</sub>

</div>

---

## 功能亮点

- **双源切换**：左上角 `[ Codex | Gemini ]` 双 Logo 胶囊一键切换。**另一侧**收到新公告时会自动高亮闪烁并显示提示点；当前正在查看的一侧收到新消息不会闪烁。
- **周历 / 月历无缝切换**：周历 `273 × 210 pt`，月历 `273 × 322 pt`，采用顶部锚定的 120Hz 四次缓出动画。
- **自然的日历交互**：
  - 月视图点击月初/月末的灰色跨月日期时原地高亮查看记录，**不会突然跳月**；
  - 点击工具栏「**今天**」按钮或日历里的今天日期，效果统一为**回到当月/当周首页（显示下次重置预告）**；
  - 点击右上角「**记录**」查看当天的重置记录。
- **低模糊高透玻璃视觉**：macOS 26+ 使用 `NSGlassEffectView`（macOS 27 下启用受保护的 `_variant = 11` 高透泡泡玻璃 + `22%` 黑色 `tintColor`，不支持的系统自动回退公开 `.clear`）；下方默认垫 `18%` 黑色衬底保证浅色壁纸可读性，打开「加深背景」后提升至 `36%`；SwiftUI 前景独立置于玻璃层上方，文字和图标不发生折射畸变。
- **图标说明**：
  - **Codex**：冰银蓝六瓣结 = 自动重置，香槟金六瓣结 = 重置卡（Banked Reset）。
  - **Gemini**：柔雾紫四角星 = 官方福利重置，空心四角星 = 可选的额度调整公告（可在设置中开关）。
- **菜单栏与设置**：单击菜单栏日历图标可将窗口置前 12 秒；右键单击窗口或菜单栏图标打开设置（显示 Gemini 提额、加深背景、锁定位置、登录时自动启动、移回主屏右上角、手动刷新、退出）。

## 实现结构

- `Core/calendar.rs`、`Core/lib.rs`、`Core/Calendar.h` — 零第三方依赖的 Rust 静态库，负责北京时间（`UTC+8`）日历计算、整月网格、公开 HTML 数据提取（`initial-summary` 与 `gr-data`）、分类去重排序、定时唤醒时机与 C ABI 接口。
- `Sources/BrandMarks.swift` — 矢量 Codex / Gemini Logo 与左上角双源闪烁切换胶囊。
- `Sources/Clock.swift`、`Sources/Notices.swift`、`Sources/Storage.swift` — 日历状态机、双源数据模型与独立本地缓存（`state.json`、`gemini.json`、`position.json`）。
- `Sources/Widget.swift`、`Sources/Renderer.swift`、`Sources/Panels.swift`、`Sources/Canvas.swift`、`Sources/Controller.swift` — AppKit 无边框桌面面板、玻璃容器、SwiftUI 视图、迷你日历叶绘制与刷新/自启控制器。
- `WidgetExtension/`、`QuotaWatch.xcodeproj` — 可选的 macOS 14+ 原生 WidgetKit 桌面小组件扩展（含 `S3` 1×1 周历小号、`M1` 2×1 双源并排中号、`M2` 2×1 可切换周历中号）。

## 原生桌面小组件（WidgetKit · macOS 14+）

<div align="center">
<img src="docs/widgets-preview.png" alt="quota-watch 原生 WidgetKit 小组件预览" width="100%" />
<sub>1×1 周历小号（S3）· 2×1 双源并排中号（M1）· 2×1 交互切换周历中号（M2）</sub>
</div>

<br>

- 本仓库的 **Release 附件包 `v3.0.0`** 为**免签名悬浮窗版**，下载解压即用，不包含任何个人证书或 Team ID。
- 如需在桌面右键「**编辑小组件**」添加原生 WidgetKit 小组件（系统要求必须签名）：
  1. 用 Xcode 打开 `QuotaWatch.xcodeproj`（工程本身**不包含**任何 `DEVELOPMENT_TEAM`）。
  2. 分别为 `QuotaWatch` 与 `QuotaWatchWidget` 两个 Target 选择你自己的 **Personal Team**（普通免费 Apple ID 即可，如提示 Bundle ID 已被占用，同步加上数字后缀并保持扩展前缀一致）。
  3. 按 **⌘R** 运行一次并去桌面添加即可。免费证书每 7 天需重新签名一次。
  4. 扩展仅声明 `app-sandbox` 与 `network.client` 权限（不依赖付费 App Groups），直接读取公开公告。

## 隐私与刷新机制

- **Codex**：仅读取 `https://whenreset.cn/zh/` 中的 `id="initial-summary"`。
- **Gemini / Antigravity**：仅读取 `https://www.geminireset.net/` 中的 `id="gr-data"`。
- 不执行网页脚本，不跟随重定向，不发送 Cookie，无需任何账号或凭据。
- 数据仅保存在本机 `~/Library/Application Support/CodexResetCalendar/`（`state.json`、`gemini.json`、`position.json`）。
- 按 **UTC+8（北京时间）** 每小时 `:00`、`:15`、`:30`、`:45` 定时刷新，附带 `ETag` / `If-None-Match`（`304`）条件请求，请求头标识 `quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)`，手动刷新冷却 5 分钟；离线时保留上次成功缓存。

> 说明：当前界面为简体中文，所有日期与时刻固定按 **UTC+8（北京时间）** 计算与显示，不随系统时区变化。

## 构建与测试

环境要求：Apple Silicon Mac，已安装 **Rust**、**Cargo**、**Swift 6** 与 **macOS SDK 26/27**（零第三方包依赖）。

```bash
./test.command    # 运行 Rust 单元测试（6 项）、Swift 集成测试（424 项断言）并生成 14 张排版样图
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
