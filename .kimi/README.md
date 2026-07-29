# Kimi Code CLI 运行时层

本目录包含 Kimi Code CLI 在本仓库工作所需的编排脚本、指南与规则。

## 目录说明

- `scripts/`: Bash 编排脚本，负责目录初始化、机械门禁、Git 安全检查
- `guides/`: 使用指南与最佳实践
- `rules/`: 针对 Kimi 运行时的约束规则
- `constitution.md`: Kimi 专属代码级规则与示例

工作流命令（`/auto-work`、`/fast-auto-work`、`/manual-work`）已注册为 Kimi Code 原生 Skill，位于 `.kimi-code/skills/`。

## 使用方式

在 Kimi Code CLI 中，直接使用 slash 命令：

```
/auto-work v0.0.1 demo-feature "需求描述"
```

或在 Bash 中调用脚本执行前置检查与门禁：

```bash
bash .kimi/scripts/auto-work.sh v0.0.1 demo-feature "需求描述"
bash .kimi/scripts/fast-auto-work.sh v0.0.1 demo-fix "修复描述"
```

## 设计原则

- 共享知识与规则在 `.ai/`，运行时实现差异在 `.kimi/`。
- 模型禁止执行 Git 命令，Git 操作由外层编排脚本或用户完成。
- 文档是跨阶段唯一通信方式。
