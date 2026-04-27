# 任务清单：AIFileBar Analytics Dashboard V2

**输入**: `specs/002-analytics-dashboard-v2/spec.md`、`specs/002-analytics-dashboard-v2/plan.md`、`specs/002-analytics-dashboard-v2/checklists/requirements.md`
**前置条件**: `plan.md`、`spec.md`

**测试**: 本功能要求至少执行 `swift build`、现有单元测试和菜单栏手工验证；涉及图表验证时，必须先关闭旧实例，再使用最新 debug app 重启验证。

## 格式：`[ID] [P?] [Story] 描述`

- **[P]**: 可并行执行（不同文件、无直接依赖）
- **[Story]**: 对应的用户故事，`US1` / `US2` / `US3` / `US4`
- 描述中包含明确文件路径，便于直接执行

## Phase 1 - Setup（规格与文档对齐）

**目的**: 先把 `002` 文档资产补齐并与当前实现对齐，避免后续任务继续沿用旧认知。

- [x] T001 在 `specs/002-analytics-dashboard-v2/spec.md` 中基于当前真实实现重写 `002` 规格文档
- [x] T002 在 `specs/002-analytics-dashboard-v2/checklists/requirements.md` 中生成 requirements checklist
- [x] T003 在 `specs/002-analytics-dashboard-v2/plan.md` 中生成实施计划，覆盖双来源、四页面、归档池、图表、日志与验证流程

---

## Phase 2 - Foundational（共享基础能力）

**目的**: 固化所有用户故事都会依赖的状态模型、接入方式、资源装配与可诊断能力。

**⚠️ 关键说明**: 这一阶段完成前，不应继续扩展新的页面能力或新交互任务。

- [x] T004 [P] [US1] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中补齐并校准实时文件、归档文件、选择状态、搜索、时间筛选、更新状态和持久化逻辑，使其与 `002 spec` 一致
- [x] T005 [P] [US1] 在 `Sources/AIFileBarApp/OpenCodeIntegration.swift` 与 `Sources/AIFileBarApp/OpenCodeEventClient.swift` 中补齐 OpenCode 端点发现、覆盖配置、连接状态、重连与错误反馈逻辑
- [x] T006 [P] [US1] 在 `Sources/AIFileBarApp/CodexSessionWatcher.swift` 中补齐 session 文件轮询、增量读取、路径提取与容错解析逻辑，并与 `002 spec` 对齐
- [x] T007 [P] [US4] 在 `Sources/AIFileBarApp/AppSystemSettings.swift` 中调整系统设置、监听设置、时间筛选和配置文件结构，使其与 `002 spec` 一致
- [x] T008 [US4] 在 `Sources/AIFileBarApp/AppDebugLogger.swift`、`Sources/AIFileBarApp/EChartsView.swift`、`Sources/AIFileBarApp/Resources/ECharts/chart-shell.html` 中补齐统一日志与图表失败路径 `ERROR` 记录
- [x] T009 [US4] 在 `agent.md` 与 `specs/002-analytics-dashboard-v2/plan.md` 中确认“关闭旧实例 -> 构建 -> 同步最新 debug app -> 重启验证”流程说明一致

**检查点**: 共享基础能力确认完成后，再进入各用户故事任务。

---

## Phase 3 - User Story 1：实时采集与文件操作（Priority: P1） 🎯 MVP

**目标**: 让 OpenCode / Codex 产生的本地文件能稳定进入实时列表，并支持核心文件操作。

**独立验证方式**: 触发 OpenCode 与 Codex 的本地文件事件，确认 `Files` 页面出现对应文件，并能执行预览、打开、Finder 显示、复制路径、停止监听。

### Tests for User Story 1

- [x] T010 [P] [US1] 运行 `swift build`，确认当前代码可构建
- [x] T011 [P] [US1] 运行现有测试 `Tests/AIFileBarAppTests/FileTreeNodeTests.swift` 与相关测试目标，确认文件树聚合逻辑不回归

### Implementation for User Story 1

- [x] T012 [P] [US1] 在 `Sources/AIFileBarApp/FileRecord.swift` 中核对实时文件实体字段，确保覆盖路径、来源、大小、引用时间、修改状态、修改事件时间、已读状态
- [x] T013 [US1] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认 OpenCode / Codex 输入统一汇聚、路径合法性检查、去重更新和结果数量控制
- [x] T014 [US1] 在 `Sources/AIFileBarApp/MenuBarRootView.swift` 与 `Sources/AIFileBarApp/FileRowView.swift` 中确认 `Files` 页面展示与文件操作入口完整
- [x] T015 [US1] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认 `open`、`preview`、`reveal`、`copy path`、`stop listening` 等操作编排符合当前规格
- [x] T016 [US1] 在 `Sources/AIFileBarApp/AIFileBarApp.swift` 与 `Sources/AIFileBarApp/SingleInstanceGuard.swift` 中确认菜单栏入口、主窗口唤起与单实例行为稳定

**检查点**: 完成后，用户应能只依赖 `Files` 页面完成实时收集与文件操作主流程。

---

## Phase 4 - User Story 2：Files / Timeline 浏览与筛选（Priority: P1）

**目标**: 让用户可以从结构和时间两个维度快速缩小范围并聚焦目标文件。

**独立验证方式**: 准备多来源、多目录、多时间点的文件记录，验证搜索、时间筛选、文件树导航、时间线分组与焦点同步。

### Tests for User Story 2

- [x] T017 [P] [US2] 运行现有测试 `Tests/AIFileBarAppTests/FileTimelineSectionTests.swift`，确认时间线分组逻辑不回归
- [x] T018 [P] [US2] 为 `Sources/AIFileBarApp/FileWatchStore.swift` 的时间筛选逻辑补充单元测试

### Implementation for User Story 2

- [x] T019 [P] [US2] 在 `Sources/AIFileBarApp/FileTreeNode.swift` 与 `Sources/AIFileBarApp/FileSidebarTreeView.swift` 中确认文件树聚合、折叠与未读标记行为
- [x] T020 [P] [US2] 在 `Sources/AIFileBarApp/FileTimelineSection.swift` 与 `Sources/AIFileBarApp/FileTimelineView.swift` 中确认按时间分组、scope 切换和区段定位行为
- [x] T021 [US2] 在 `Sources/AIFileBarApp/DateTimeFilterBar.swift`、`Sources/AIFileBarApp/OpenCodeIntegration.swift`、`Sources/AIFileBarApp/FileWatchStore.swift` 中确认时间筛选字段、范围计算与 UI 交互一致
- [x] T022 [US2] 在 `Sources/AIFileBarApp/MenuBarRootView.swift` 中确认 `Files` 页与 `Timeline` 页共享同一筛选结果与焦点状态
- [x] T023 [US2] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认未读/已读、当前可见结果自动标记已读、菜单栏未读数逻辑一致

**检查点**: 完成后，用户应能独立使用 `Files` 和 `Timeline` 页面进行结构化与时间化浏览。

---

## Phase 5 - User Story 3：停止监听与归档数据池（Priority: P2）

**目标**: 让实时工作区中的文件退出监听后不丢失，而是沉淀为可分析的历史数据。

**独立验证方式**: 对单个文件、已选文件和全部文件执行停止监听，确认其进入归档池，并带正确归档原因和时间。

### Implementation for User Story 3

- [x] T024 [P] [US3] 在 `Sources/AIFileBarApp/ArchiveRecord.swift` 中确认归档记录结构、归档时间和归档原因定义与 `002 spec` 一致
- [x] T025 [US3] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认单个停止、批量停止、清空监听三种归档流转逻辑
- [x] T026 [US3] 在 `Sources/AIFileBarApp/MenuBarRootView.swift` 与 `Sources/AIFileBarApp/FileTimelineView.swift` 中确认用户能从实时页入口触发归档动作
- [x] T027 [US3] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认归档池持久化、重启恢复与搜索过滤行为

**检查点**: 完成后，实时监听与历史数据池的边界应清晰，且停止监听不再等同于数据删除。

---

## Phase 6 - User Story 4：数据报告、系统配置与运行反馈（Priority: P2)

**目标**: 让用户既能看懂历史数据趋势，也能稳定配置与维护这个本地工具。

**独立验证方式**: 构造归档数据后打开 `Data` 页验证摘要和图表，再打开 `System` 页验证主题、语言、默认编辑器、监听设置、配置文件和更新检查。

### Implementation for User Story 4

- [x] T028 [P] [US4] 在 `Sources/AIFileBarApp/ArchiveDashboardView.swift` 中确认摘要指标、报告叙述、最近记录、空状态和归档子集统计逻辑
- [x] T029 [P] [US4] 在 `Sources/AIFileBarApp/EChartsView.swift`、`Sources/AIFileBarApp/Resources/ECharts/chart-shell.html`、`Sources/AIFileBarApp/Resources/ECharts/echarts.min.js` 中确认图表资源、shell 初始化、运行态检查与错误日志
- [x] T030 [P] [US4] 在 `Sources/AIFileBarApp/AppSystemSettings.swift` 与 `Sources/AIFileBarApp/MenuBarRootView.swift` 中确认主题、语言、默认编辑器、监听端口、监听目录、忽略目录、自动更新选项 UI 与数据绑定
- [x] T031 [US4] 在 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认配置文件打开、导入、导出和默认路径行为
- [x] T032 [US4] 在 `Sources/AIFileBarApp/AppUpdateService.swift` 与 `Sources/AIFileBarApp/FileWatchStore.swift` 中确认自动检查更新、手动检查更新和状态反馈行为
- [x] T033 [US4] 在 `Sources/AIFileBarApp/AIFileBarApp.swift` 与 `Sources/AIFileBarApp/MenuBarRootView.swift` 中确认菜单栏入口、状态文案和页面跳转行为

**检查点**: 完成后，用户应能从 `Data` 页读懂历史数据，从 `System` 页完成长期配置与维护。

---

## Phase 7 - Polish & Cross-Cutting Concerns

**目的**: 收口跨故事的一致性、验证流程和文档说明。

- [x] T034 [P] 更新 `specs/002-analytics-dashboard-v2/spec.md`、`plan.md`、`checklists/requirements.md`、`tasks.md` 的交叉引用，确保术语一致
- [x] T035 [P] 在 `agent.md` 中补充或确认最新 debug app 验证注意事项，尤其是禁止使用旧 `dist/AIFileBar.app`
- [x] T036 关闭当前运行中的 AIFileBar 实例后，重新执行 `swift build`
- [x] T037 使用最新构建产物更新 `.build/debug-app/AIFileBar.app` 并重启应用验证当前代码
- [x] T038 手工验证 OpenCode / Codex 接入、Files / Timeline / Data / System 四页主流程
- [x] T039 手工验证停止监听后的归档流转、图表展示与 `~/Library/Logs/AIFileBar/app-debug.log` 日志可诊断性
- [x] T040 重启应用并复验持久化恢复、菜单栏未读数、配置与更新状态反馈

---

## 依赖与执行顺序

### 阶段依赖

- **Phase 1（Setup）**: 已完成，可直接作为后续文档基线
- **Phase 2（Foundational）**: 阻塞所有新的故事扩展任务
- **Phase 3（US1）**: 依赖 Phase 2 完成
- **Phase 4（US2）**: 依赖 Phase 2 完成，可与 US1 部分并行，但共享 `FileWatchStore.swift` 时需顺序处理
- **Phase 5（US3）**: 依赖 Phase 2 完成，并与 US1/US2 的实时文件语义保持一致
- **Phase 6（US4）**: 依赖 Phase 2 完成，并依赖 US3 的归档池语义稳定
- **Phase 7（Polish）**: 依赖目标用户故事完成

### 用户故事依赖

- **US1**: 基础 MVP，可最先完成并独立验证
- **US2**: 建立在 US1 的实时文件集合之上，但可作为独立浏览层验证
- **US3**: 建立在 US1 的停止监听行为之上
- **US4**: 依赖 US3 的归档池和共享配置/日志基础能力

### 并行机会

- `OpenCodeIntegration.swift`、`CodexSessionWatcher.swift`、`AppSystemSettings.swift`、`AppDebugLogger.swift` 的基础核对任务可并行
- `FileTreeNode.swift` / `FileSidebarTreeView.swift` 与 `FileTimelineSection.swift` / `FileTimelineView.swift` 可并行
- `ArchiveDashboardView.swift` 与 `AppUpdateService.swift` / `AppSystemSettings.swift` 可并行
- 文档交叉引用和 `agent.md` 收尾可并行

## 实施策略

### MVP First

1. 完成 Phase 2 共享基础能力确认
2. 完成 US1
3. 先关闭旧实例，再构建并用最新 debug app 验证 US1 主流程
4. 确认实时采集与文件操作稳定后，再进入后续故事

### 增量交付

1. US1：实时采集与文件操作
2. US2：浏览与筛选增强
3. US3：归档数据池
4. US4：报表、配置、更新与运行反馈
5. 每一步都要求可独立验证，不依赖“全部完成后再统一检查”

## 说明

- `[P]` 任务表示理论上可以并行，但若同时修改 `Sources/AIFileBarApp/FileWatchStore.swift`，实际执行时应串行处理。
- 所有 app 行为验证都应以最新 debug app 为准，不得拿旧 `dist/AIFileBar.app` 作为验证结果。
- 涉及图表的验证若失败，优先检查 `~/Library/Logs/AIFileBar/app-debug.log`。
