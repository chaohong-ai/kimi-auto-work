# Shared AI Workspace

本目录是跨 AI agent 的共享上下文层，目标是让不同 agent 在同一仓库内读取一致的项目事实、工程原则和工作约定。

## 目录说明

- `context/project.md`: 项目背景、架构、技术栈、目录语义（精简版，始终加载）
- `constitution.md`: 项目级工程宪法核心原则（精简版，始终加载）
- `constitution/backend.md`: 后端并发 / 生命周期 / 错误处理详细规则（按需加载）
- `constitution/testing-review.md`: 测试验收、Plan Review 硬检查、Develop 产物核验（按需加载）
- `constitution/cross-module.md`: 跨模块 API 通信规则（按需加载）
- `skills/README.md`: 共享 skill 索引与兼容约定

## 分层约定

- `.ai/`: 跨 agent 共享知识，作为单一事实源
- `.kimi/`: Kimi Code CLI 专用运行时层
- `KIMI.md`: Kimi 的入口文件，先指向共享层，再补充 Kimi 层
- `AGENTS.md`: 通用入口文件，指向共享层

## 按需加载策略

核心原则文件（`constitution.md` + `context/project.md`）始终加载，提供基本工程约束。

详细规则按模块拆分到子目录，仅在涉及对应模块时加载：
- 改 Backend → 加载 `constitution/backend.md` + `context/backend-lifecycle.md`
- 做 Review → 加载 `constitution/testing-review.md` + `context/reviewer-brief.md`
- 改跨模块 API → 加载 `constitution/cross-module.md`

## 能共享与不能共享的内容

- 可以共享：项目知识、工程宪法、目录语义、工作流文档、skill 文档、架构文档
- 不能完全仓库内共享：运行时权限、hooks、生效方式、原生 command/skill 装载机制
- 因此本仓库的策略是"共享知识与规则，保留各 agent 的运行时实现差异"

## 维护规则

当项目知识发生变化时：

1. 先更新 `.ai/`
2. 再检查 `.kimi/` 中是否有需要同步的运行时说明
3. 避免在多个位置分别维护同一份项目事实
4. **任务文件（`task-*.md`）是局部实现描述，不得单方面覆盖 `.ai/` 中已固化的跨模块合同**；若 task 文件与 `.ai/` 冲突，执行者以 `.ai/` 为准；确需修改合同，必须先更新 `.ai/` 后再落地代码。
