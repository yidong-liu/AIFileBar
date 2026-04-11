# 任务清单：OpenCode 菜单栏文件接入基础能力

**输入**: `specs/001-menu-bar-ai-file-collection/spec.md`、`specs/001-menu-bar-ai-file-collection/plan.md`

## 阶段 1 - 基础能力

- [x] T001 在 `AIFileBar/Sources/AIFileBarApp/AIFileBarApp.swift` 中创建 macOS 菜单栏应用骨架
- [x] T002 在 `AIFileBar/Sources/AIFileBarApp/FileSource.swift` 和 `AIFileBar/Sources/AIFileBarApp/FileRecord.swift` 中定义初始来源与文件模型
- [x] T003 在 `AIFileBar/Sources/AIFileBarApp/FileWatchStore.swift` 中加入初始持久化与刷新编排

## 阶段 2 - 初始目录扫描原型

- [x] T004 在 `AIFileBar/Sources/AIFileBarApp/FileWatchStore.swift` 中为已启用来源实现有限数量的目录扫描
- [x] T005 在 `AIFileBar/Sources/AIFileBarApp/MenuBarRootView.swift` 中构建菜单栏文件列表与搜索界面
- [x] T006 在 `AIFileBar/Sources/AIFileBarApp/FileRowView.swift` 中构建单文件的预览、打开、显示、复制路径操作
- [x] T007 在 `AIFileBar/Sources/AIFileBarApp/SettingsView.swift` 中构建来源管理设置页

## 阶段 3 - 验证与文档

- [x] T008 使用 `swift build` 验证项目可以成功构建
- [x] T009 在 `AIFileBar/README.md` 中记录项目目标与本地运行方式
- [x] T010 在 `AIFileBar/Sources/AIFileBarApp/` 中用 OpenCode 集成状态模型替换 `FileSource` 驱动的目录扫描模型
- [x] T011 在 `AIFileBar/Sources/AIFileBarApp/` 中新增 OpenCode 事件客户端，连接本地 Server 并解码带文件信息的 message-part 载荷
- [x] T012 重构 `FileWatchStore.swift`，使其摄取 OpenCode 事件、去重文件路径并维护有限数量的最近结果
- [x] T013 更新 `MenuBarRootView.swift`，改为展示 OpenCode 连接状态，而不是扫描/来源状态
- [x] T014 简化 `SettingsView.swift`，使其只保留 OpenCode 集成控制和重连反馈
- [x] T015 在 OpenCode 接入验证完成后，移除或替换过时的目录扫描模型代码
- [x] T016 手工验证本地 OpenCode 事件接入、重连行为、搜索与原生文件操作
