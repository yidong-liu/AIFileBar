# 实施计划：AIFileBar Analytics Dashboard V2

**分支**: `002-analytics-dashboard-v2` | **日期**: 2026-04-27 | **规格文档**: `specs/002-analytics-dashboard-v2/spec.md`  
**输入**: 来自 `specs/002-analytics-dashboard-v2/spec.md` 的功能规格说明

## 概要

基于当前真实实现整理并固化 AIFileBar 的 v2 产品面：将原先偏“实时文件收集”的能力，正式收敛为一个本地优先的 macOS 菜单栏应用工作流，覆盖 OpenCode + Codex 双来源接入、实时文件页、时间线页、归档数据池、ECharts 数据报告页、系统配置页、更新检查与调试日志。技术上继续使用 SwiftUI + AppKit + Foundation 的原生桌面实现，保留本地文件系统为事实来源，并通过有限结果集、持久化缓存、显式状态反馈与统一日志来保证可用性与可诊断性。

## 技术上下文

**语言/版本**: Swift 5.9  
**主要依赖**: SwiftUI、AppKit、Foundation、UniformTypeIdentifiers、MijickCalendarView、本地打包 ECharts 资源  
**存储**: `UserDefaults` + 本地配置文件 `~/Library/Application Support/AIFileBar/settings.json` + SwiftPM 打包资源  
**测试方式**: `swift build`、现有 Swift 单元测试、菜单栏手工验证、最新 debug app 重启验证流程  
**目标平台**: macOS 13+  
**项目类型**: Swift Package 原生桌面菜单栏应用  
**性能目标**: 在普通 Apple Silicon 开发机上保持菜单栏与主窗口响应流畅；实时文件集合与图表渲染保持有限结果集下可读、可交互  
**约束**: 本地优先、非破坏性文件处理、不得依赖目录扫描发现文件、图表资源必须随应用本地打包、测试前必须关闭旧实例并使用最新代码重启 debug app  
**规模/范围**: 单用户本地应用；双来源 AI 文件接入；四个主页面；一套归档数据池；一套本地配置与更新检查流程

## 宪章检查

- 菜单栏优先：通过 `MenuBarExtra` 驱动的常驻应用、菜单栏入口和主窗口四页导航满足。
- 本地文件事实来源：通过 OpenCode 事件流与 Codex 本地 session 文件派生文件路径，并以本地文件元数据补齐展示信息满足。
- 默认安全：当前仅提供预览、打开、Finder 显示、复制路径、停止监听、配置导入导出等非破坏性操作，满足约束。
- 渐进式性能：通过去重、有限结果集、过滤后展示、持久化缓存、图表基于归档子集计算、显式状态反馈满足。
- 先有规格再扩展：本次 `002` 计划即用于把当前已扩展能力正式纳入规格体系，满足要求。

当前计划未发现需要额外豁免宪章的实现方向。

## 项目结构

### 文档产物（本 feature）

```text
specs/002-analytics-dashboard-v2/
├── spec.md
├── plan.md
├── checklists/
│   └── requirements.md
├── research.md          # 如后续需要补充设计分析
├── data-model.md        # 如后续需要补充实体与关系说明
├── quickstart.md        # 如后续需要补充验证流程
├── contracts/           # 如后续需要补充事件契约说明
└── tasks.md             # 下一阶段产出
```

### 源码结构（仓库根目录）

```text
AIFileBar/
├── Package.swift
├── Sources/AIFileBarApp/
│   ├── AIFileBarApp.swift
│   ├── AppDebugLogger.swift
│   ├── AppRuntimeInfo.swift
│   ├── AppSystemSettings.swift
│   ├── AppThemeColors.swift
│   ├── AppUpdateService.swift
│   ├── ArchiveDashboardView.swift
│   ├── ArchiveRecord.swift
│   ├── CodexSessionWatcher.swift
│   ├── DateTimeFilterBar.swift
│   ├── EChartsView.swift
│   ├── FileRecord.swift
│   ├── FileRowView.swift
│   ├── FileSidebarTreeView.swift
│   ├── FileTimelineSection.swift
│   ├── FileTimelineView.swift
│   ├── FileTreeNode.swift
│   ├── FileWatchStore.swift
│   ├── MenuBarRootView.swift
│   ├── OpenCodeEventClient.swift
│   ├── OpenCodeIntegration.swift
│   ├── SettingsView.swift
│   ├── SingleInstanceGuard.swift
│   └── Resources/
│       └── ECharts/
│           ├── chart-shell.html
│           └── echarts.min.js
├── Tests/AIFileBarAppTests/
│   ├── FileTimelineSectionTests.swift
│   └── FileTreeNodeTests.swift
├── specs/001-menu-bar-ai-file-collection/
└── specs/002-analytics-dashboard-v2/
```

**结构决策**: 继续沿用单一 Swift Package 桌面应用结构，不拆分独立前后端或多模块工程。原因是当前功能都围绕同一 macOS 本地菜单栏应用展开，核心复杂度来自状态管理、页面组织、事件接入和本地资源打包，而不是进程边界或服务拆分。

## 实施阶段

### 阶段 0 - 规格与实现对齐

- 以当前真实代码为基线，确认 `002 spec`、`requirements checklist`、`plan` 三者一致。
- 明确 `001 -> 002` 的产品演进点，避免后续任务继续沿用过时的 OpenCode-only 认知。
- 将“测试前关闭旧实例、使用最新代码重启 debug app”的验证约束纳入后续文档和执行习惯。

### 阶段 1 - 核心状态与双来源接入固化

- 以 `FileWatchStore` 为中心梳理系统主状态：实时文件、归档文件、时间筛选、选择状态、配置状态、更新状态。
- 固化 OpenCode 接入模型，包括端点发现、覆盖配置、连接状态、重连、错误反馈。
- 固化 Codex session watcher 的轮询、增量读取、路径提取与容错规则。
- 明确文件去重、路径过滤、来源标记、未读状态与持久化策略。

### 阶段 2 - 页面体验与交互分层

- 固化 `Files` 页面：文件树、搜索、时间筛选、多选、文件动作、未读统计。
- 固化 `Timeline` 页面：按时间分组、scope 切换、区段定位、文件焦点同步。
- 固化 `Data` 页面：归档摘要、报告叙述、最近记录、图表卡片。
- 固化 `System` 页面：主题、语言、默认编辑器、监听端口、监听目录、忽略目录、配置文件导入导出、更新检查。

### 阶段 3 - 归档数据池与图表运行稳定性

- 明确“停止监听 -> 归档池”的行为语义，以及单个停止、批量停止、清空监听三类归档原因。
- 保证归档数据池是 `Data` 页唯一统计基础，避免实时数据与归档数据语义混淆。
- 固化 ECharts 本地资源打包、WebView shell 初始化、运行态检查、失败日志与空状态渲染。
- 保证图表异常时可从统一日志中定位到资源加载、脚本执行、运行时缺失等具体失败路径。

### 阶段 4 - 验证与交付收口

- 运行最小质量门：`swift build`。
- 运行已有单元测试，重点覆盖时间线与文件树聚合逻辑。
- 按约定手工验证完整菜单栏流程：关闭旧实例、重建、同步最新 debug app、重启、验证最新行为。
- 验证 OpenCode / Codex 接入、实时文件页、时间线页、停止监听后进入数据池、图表展示、配置持久化、菜单栏未读数、更新状态反馈。

## 关键设计决策

### 1. 保持本地优先与事件驱动发现

- 文件发现仅来自 OpenCode 事件流和 Codex session 内容。
- 监听目录与忽略目录只用于过滤已发现路径，不用于主动扫描目录。
- 这样可以保持产品语义清晰：AI 触达过的文件才进入 AIFileBar。

### 2. 继续使用单一主 Store 管理跨页状态

- 当前 `FileWatchStore` 已承担实时数据、归档数据、筛选、配置、更新检查等主状态。
- 对于现阶段单应用、单窗口、强关联页面的产品形态，继续集中管理比拆分多层状态容器更简单可控。

### 3. 将“停止监听”定义为进入历史分析层，而不是删除

- `Files` / `Timeline` 面向实时工作区。
- `Data` 面向长期数据池。
- 这一区分让产品同时拥有“当前工作流视图”和“历史报告视图”，也是 `002` 相比 `001` 的核心升级。

### 4. 图表资源必须本地打包并可诊断

- ECharts 资源属于运行时关键资产，必须随应用本地打包。
- 不能依赖远程网络，也不能接受静默空白失败。
- 因此需要保留统一日志、shell 探针和显式 `ERROR` 路径。

## 风险与缓解措施

- OpenCode 事件结构可能继续变化：通过容错解析、状态反馈和日志记录降低风险。
- Codex session 内容格式可能存在混合文本或非路径输出：通过正则提取、去重和路径合法性过滤降低误报。
- 图表依赖本地资源装配，debug app 若未同步最新 bundle 可能出现“代码已更新但资源仍旧版”的假象：通过固定的重启与同步验证流程降低风险。
- 归档池和实时池若语义不清，可能让用户误解“停止监听”是否删除数据：通过页面文案和规格定义明确“进入数据池，不是删除”。
- 持久化状态增长后可能影响可读性或性能：通过有限结果集、归档统计按筛选子集计算和必要的状态裁剪降低风险。

## 手工验证

1. 关闭当前正在运行的 AIFileBar 实例，确保不在旧进程基础上验证。
2. 在仓库根目录运行 `swift build`，确认当前代码可构建。
3. 如需验证 app bundle，使用最新 SwiftPM 构建产物更新 `.build/debug-app/AIFileBar.app`，不要使用旧的 `dist/AIFileBar.app`。
4. 同步以下最新产物到 `.build/debug-app/AIFileBar.app`：
   - 二进制：`.build/arm64-apple-macosx/debug/AIFileBar`
   - 资源：`.build/arm64-apple-macosx/debug/AIFileBar_AIFileBarApp.bundle`
5. 启动最新 debug app，并确认运行进程路径指向 `.build/debug-app/AIFileBar.app`，而不是 `dist/AIFileBar.app`。
6. 确认日志出现应用启动、主窗口展示、状态栏可见等关键记录。
7. 触发 OpenCode 文件事件，确认 `Files` 页面出现对应文件，并可执行预览、打开、Finder 显示、复制路径。
8. 触发 Codex session 文件输出，确认对应文件能被增量识别并进入实时列表。
9. 在 `Files` 页面验证搜索、时间筛选、多选、未读数、停止监听。
10. 在 `Timeline` 页面验证时间分组、scope 切换、焦点定位。
11. 对单个文件、多个文件、全部文件执行停止监听，确认它们进入 `Data` 页面并带有正确归档原因。
12. 在 `Data` 页面验证摘要卡片、叙述文本、来源分布、归档原因、文件类型、近 7 天走势四类图表正常显示。
13. 在 `System` 页面验证主题、语言、默认编辑器、监听端口、监听目录、忽略目录、配置文件导入导出、更新检查。
14. 重启应用，确认实时文件、归档文件、配置与筛选状态能恢复。
15. 若图表异常，优先检查 `~/Library/Logs/AIFileBar/app-debug.log`，确认是否存在资源加载、脚本语法错误或 `echarts_runtime_missing` 等显式错误日志。

## 复杂度跟踪

当前无需记录额外复杂度豁免项。
