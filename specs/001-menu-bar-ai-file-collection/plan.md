# 实施计划：OpenCode 菜单栏文件接入基础能力

**分支**: `001-menu-bar-ai-file-collection` | **日期**: 2026-04-10 | **规格文档**: `specs/001-menu-bar-ai-file-collection/spec.md`
**输入**: 来自 `specs/001-menu-bar-ai-file-collection/spec.md` 的功能规格说明

## 概要

构建一个基于 SwiftUI 的原生 macOS 菜单栏应用，连接本地 OpenCode 事件流，从 message-part 事件中提取文件引用，展示最近被引用的本地文件，并提供预览、打开、在 Finder 中显示、复制路径等操作。v1 保持 OpenCode-only、本地优先，并通过结果数量限制保证性能。

## 技术上下文

**语言/版本**: Swift 5.9  
**主要依赖**: SwiftUI、AppKit、Foundation  
**存储**: 使用 `UserDefaults` 保存集成状态与有限数量的最近文件缓存  
**平台**: macOS 13+  
**项目类型**: Swift Package 可执行菜单栏应用  
**测试方式**: `swift build` 加菜单栏流程的手工验证  
**约束**: 非破坏性文件处理、菜单栏优先 UX、依赖本地 OpenCode 事件流、以本地文件系统元数据为展示权威来源  
**规模/范围**: 单用户本地应用，一个 OpenCode 集成，有限数量的最近文件结果

## 宪章检查

- 菜单栏优先：通过将主要发现流程和操作放在 `MenuBarExtra` 中满足。
- 本地文件事实来源：通过从 OpenCode 事件中派生条目，并使用本地文件系统补齐展示元数据来满足。
- 默认安全：通过在 v1 中仅提供只读类操作来满足。
- 渐进式性能：通过限制事件派生结果数量和提供可感知重连状态来满足。
- 先有规格再扩展：未来对非 OpenCode 适配器的支持保留为后续规格。

## 项目结构

```text
AIFileBar/
├── Sources/AIFileBarApp/
│   ├── AIFileBarApp.swift
│   ├── OpenCodeIntegration.swift
│   ├── FileRecord.swift
│   ├── FileWatchStore.swift
│   ├── MenuBarRootView.swift
│   ├── FileRowView.swift
│   └── SettingsView.swift
├── specs/001-menu-bar-ai-file-collection/
│   ├── spec.md
│   ├── plan.md
│   └── tasks.md
└── README.md
```

## 阶段拆分

### 阶段 1 - 接入模型与集成骨架

- 创建菜单栏应用入口和设置页面场景
- 定义 OpenCode 集成状态与 `FileRecord`
- 用 `UserDefaults` 持久化集成状态与有限数量的最近结果

### 阶段 2 - OpenCode 接入与用户操作

- 连接 OpenCode 本地事件流并解码 message-part 载荷
- 提取、去重、排序并限制引用本地文件结果数量
- 接通预览、打开、在 Finder 中显示和复制路径等动作

### 阶段 3 - 交互与验证

- 增加搜索与可见的 OpenCode 连接状态
- 验证重连和降级场景流程
- 确认项目可构建并补充使用文档

## 风险与缓解措施

- OpenCode 事件契约可能演进；通过容错解码和明确处理不支持的载荷来缓解。
- 本地 OpenCode 在应用启动时可能不可用；通过重连逻辑和可见状态提示来缓解。
- 预览行为可能因文件类型不同而不同；通过依赖标准 macOS 预览/打开流程来缓解。

## 手工验证

1. 在 `AIFileBar/` 中运行 `swift build`
2. 在 `AIFileBar/` 中运行 `swift run`
3. 启动本地 OpenCode，并确保其事件服务可用
4. 触发至少一条包含 file part 的 OpenCode 消息事件
5. 确认最近引用的文件按时间从新到旧显示
6. 确认搜索可按文件名和路径过滤
7. 确认预览、打开、在 Finder 中显示、复制路径等动作正常工作
8. 重启应用并确认 OpenCode 集成能够自动重连
