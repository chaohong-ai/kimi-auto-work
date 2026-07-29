# 上下文修复指南

## 触发条件

当 Kimi 在工作中反复遗漏同类约束、边界条件或已有项目模式时，需要判断是否为"上下文缺口"：

- 方案/实现明显违背项目既有事实，但不是单次粗心
- 某类问题已经不适合只靠本轮修复解决，应该沉淀为长期规则

## 处理顺序

1. **共享知识优先**：项目事实、术语、架构约束、通用工作约定，优先补到 `.ai/`
2. **Kimi 运行时其次**：仅影响 Kimi 工作方式的规则，补到 `.kimi-code/skills/`、`.kimi/guides/`、`.kimi/rules/`
3. **本轮闭环必须完成**：发现上下文缺口后，不只写报告，还要在流程内补文档，再让 Kimi 基于新上下文继续修复

## 沉淀位置判断

| 规则类型 | 落点 |
|----------|------|
| 项目事实、技术栈、目录语义 | `.ai/context/project.md` |
| 通用工程原则 | `.ai/constitution.md` |
| 模块级工程约束 | `.ai/constitution/{module}.md` |
| Review 统一规则 | `.ai/context/reviewer-brief.md` |
| Kimi 专属命令/工作流 | `.kimi-code/skills/<name>/SKILL.md` |
| Kimi 专属约束/规则 | `.kimi/rules/*.md` |
| Kimi 使用指南 | `.kimi/guides/*.md` |

## 目标

- 同类错误在后续 auto-work 中不再重复出现
- 让 Kimi 的执行能力随着工作流迭代持续变强，而不是每次从头踩坑
