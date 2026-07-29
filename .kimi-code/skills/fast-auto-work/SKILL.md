---
name: fast-auto-work
description: 面向小改动的快速开发流程，跳过调研/方案/验收文档，只做实现 + 编译 + 相关测试
whenToUse: 当用户要求快速完成小改动、Bug 修复或小范围扩展（通常 ≤3 个实现文件），不需要调研/方案/验收流程时使用
argument-hint: <version_id> <feature_name> [需求描述]
---

## 适用范围

`/fast-auto-work` 只用于**快速开发**：

- 已有系统上的直接修改、Bug 修复、小范围扩展
- 预期改动不大，通常在 `<= 3` 个实现文件内
- 项目中已有可复用模式，不需要前置调研或方案设计

**不适用：**

- 新系统设计、跨模块联动、契约变更
- 需要 research / feature / plan / task 拆分的需求
- 需要正式验收、模块文档归档、自动推送的场景

命中以上情况时，改用 `/auto-work` 或 `/manual-work`。

---

## 参数解析

参数格式：`<version_id> <feature_name> [需求描述（剩余部分，可选）]`

1. 第一个词：`version_id`
2. 第二个词：`feature_name`
3. 剩余部分：补充需求描述

需求来源按以下顺序合并：

1. `Docs/Version/{version_id}/{feature_name}/idea.md`
2. 用户传入的补充需求

若两者都不存在，则要求用户先补需求。

---

## 执行

调用 Bash：

```bash
bash .kimi/scripts/fast-auto-work.sh "{VERSION_ID}" "{FEATURE_NAME}" "{用户输入的补充需求}"
```

脚本行为：

- 强制按 `direct + S` 快路径启动
- 不生成 `feature.md`、`plan.md`、`tasks/task-*.md`
- 不做调研循环、方案 review、验收报告、模块文档、git push
- 保留编译门禁和相关测试门禁
- 默认**不自动 commit**
- 默认要求**干净工作区**；若启动前工作区已脏，脚本会中止并要求先清理
- 若实际 diff 超出快路径范围，生成 escalation 文件并提示改用 `/auto-work`

可选环境变量：

- `FAST_AUTO_WORK_COMMIT=1`：开发和门禁通过后，自动创建本地 commit
- `FAST_AUTO_WORK_GATE_TIMEOUT=<seconds>`：限制单条构建/测试命令的最长时间，默认 `900`

---

## 产物

快流程的产物落在：

- `Docs/Version/{version_id}/{feature_name}/classification.txt`
- `Docs/Version/{version_id}/{feature_name}/fast-auto-work-log.md`
- `Docs/Version/{version_id}/{feature_name}/fast-auto-work-escalation.md`（仅失败或超出快路径范围时生成）
- `Docs/Version/{version_id}/{feature_name}/fast-auto-work-artifacts/`（实现输出、构建输出、测试输出）

这条命令的目标是**尽快把代码改出来并做最小但可靠的机械验证**，不是替代正式交付流程。
