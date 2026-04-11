# AIFileBar

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-111111?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/OpenCode-%E4%BA%8B%E4%BB%B6%E9%A9%B1%E5%8A%A8-0F172A?style=for-the-badge" alt="OpenCode event driven" />
  <img src="https://img.shields.io/badge/Codex-JSONL%20%E5%A2%9E%E9%87%8F%E8%A7%A3%E6%9E%90-1F2937?style=for-the-badge" alt="Codex JSONL" />
</p>

<p align="center">
  <img src="https://img.shields.io/github/v/release/yidong-liu/AIFileBar?style=for-the-badge" alt="GitHub release" />
  <img src="https://img.shields.io/github/license/yidong-liu/AIFileBar?style=for-the-badge" alt="License" />
  <img src="https://img.shields.io/github/last-commit/yidong-liu/AIFileBar?style=for-the-badge" alt="Last commit" />
</p>

AIFileBar 是一个原生 macOS 菜单栏应用，用来收集和浏览 AI 编码工具在真实事件流里提到过的本地文件。

它不会扫描业务目录来猜测哪些文件重要，而是只接收来自 OpenCode 与 Codex 事件中的文件路径，再提供文件树、卡片列表、未读状态、搜索过滤和快速打开操作。

## 核心特点

- 只认 AI 事件里的文件路径，不扫描工作区目录
- 同时支持 OpenCode 实时事件流与 Codex JSONL 会话增量解析
- 菜单栏常驻，可快速查看最近被 AI 提到或修改过的文件
- 支持未读标记、时间过滤、批量停止监听、快速打开与 Finder 定位
- 本地优先，不依赖云端文件索引

## 工作方式

AIFileBar 严格基于事件驱动：

- OpenCode：从本地事件流中提取文件路径
- Codex：从 `~/.codex/sessions/**/*.jsonl` 增量读取并提取文件路径

当前还增强了输出文本中的路径解析能力，例如工具输出、任务结果、文件 URL 等场景。

## 适用场景

- 想快速知道 AI 刚刚改了哪些文件
- 一个会话里涉及多个目录，不想靠 Finder 手动翻
- 希望把 AI 产出的文件浏览入口固定在菜单栏
- 希望避免目录扫描带来的噪声文件

## 界面预览

<p align="center">
  <img src="./docs/assets/image.png" alt="AIFileBar 应用界面截图" width="100%" />
</p>

## 安装与运行

当前 Release 会提供 `.dmg` 安装包。

本地开发运行：

```bash
swift run AIFileBar
```

用 Xcode 打开：

```bash
open Package.swift
```

## 功能列表

- OpenCode 文件引用收集
- Codex 文件引用收集
- 文件名 / 全路径 / 来源搜索
- 引用时间 / 修改时间过滤
- 未读 / 已读状态管理
- 默认编辑器配置
- 菜单栏图标与未读提示
- 版本显示与 GitHub Releases 更新检查
- 单实例运行保护

## 配置文件

默认配置文件路径：

```text
~/Library/Application Support/AIFileBar/settings.json
```

可以在设置页中直接：

- 调整监听目录与忽略目录
- 配置 OpenCode 地址
- 配置监听端口
- 导入 / 导出配置文件
- 手动检查新版本

## 项目结构

- `Sources/AIFileBarApp/`：应用源码
- `Tests/AIFileBarAppTests/`：测试代码
- `specs/001-menu-bar-ai-file-collection/`：需求规格、计划与任务拆解

## 开源说明

这个项目面向真实 AI 编码工作流，重点是把“AI 在事件里实际提到过的文件”整理成一个可浏览、可筛选、可打开的桌面入口。

如果你也在本地使用 OpenCode、Codex 或类似工具，这个项目就是为这种场景设计的。

## License

MIT，见 `LICENSE`。
