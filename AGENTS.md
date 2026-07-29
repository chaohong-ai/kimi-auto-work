# Kimi Agent Context

本仓库已整理为 `Kimi Code CLI` 可用的工作目录。

开始任何规划、开发、评审前，先读取以下共享上下文：

1. `.ai/context/project.md` — 项目概览、技术栈、领域隔离声明（精简版，始终加载）
2. `.ai/constitution.md` — 工程宪法核心原则（精简版，始终加载）
3. 按需加载详细规则（根据命中模块，**不同领域的规则互不加载**）：
   - Backend → `.ai/constitution/backend.md` + `.ai/context/backend-lifecycle.md`
   - Review → `.ai/constitution/testing-review.md` + `.ai/context/reviewer-brief.md`
   - 跨模块 API → `.ai/constitution/cross-module.md`
4. `Docs/Architecture/` — 涉及特定模块时读取

## Agent 专用上下文

- **Kimi Code CLI**: `KIMI.md`（入口，自动加载）→ 引用 `.ai/` + `.kimi/constitution.md`

## 工作流

- `/auto-work` — 全自动：调研 → 方案 → 方案 Review → 开发 → 开发 Review → 验收 → 推送
- `/fast-auto-work` — 快速通道：直接开发 + 编译/测试门禁（仅小改动）
- `/manual-work` — 人工主导：生成分类与 plan，由人工确认后执行

三个工作流已注册为项目级 Skill（`.kimi-code/skills/<name>/SKILL.md`），在 CLI 中直接用 `/<name>` 调用。

## 补充约定

- `.ai/` 是跨 agent 共享知识，作为单一事实源。
- `.kimi/` 是 Kimi Code CLI 运行时层，保留 commands、skills、scripts、guides 等 Kimi 专用能力。
- 如果需要理解既有自动化流程、命令体系或技能设计，再读取 `.kimi/` 下对应文件。
- 如共享文档与 agent 专用运行时文档冲突，以 `.ai/constitution.md` 的项目规则为准；agent 专用文件只负责运行方式差异，不改变项目事实和工程约束。
- 修改项目级知识、宪法、术语、目录约定时，优先更新 `.ai/`，再按需同步到 `.kimi/`。
