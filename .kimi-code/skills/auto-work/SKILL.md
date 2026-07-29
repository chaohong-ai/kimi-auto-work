---
name: auto-work
description: 给一个需求，AI 自动完成调研 → 方案 → 方案 Review → 开发 → 开发 Review → 验收 → 推送全流程
whenToUse: 当用户要求全自动完成一个需求的开发交付（调研、方案、开发、验收、推送）时使用
argument-hint: <version_id> <feature_name> [需求描述]
---

## 设计原则

### 1. 独立执行单元，独立上下文

- 每个可独立完成的工作阶段，尽量在独立的 Kimi 调用或 Agent 中执行，减少历史污染。
- 执行单元之间不共享运行时上下文，只通过持久化文档交流。
- 禁止在一个执行单元中堆积多个阶段的工作。

### 2. 文档是唯一的跨执行单元通信方式

- 每个执行单元的输入必须来自文件系统中的文档（需求文档、plan、task 定义等）。
- 每个执行单元的输出必须持久化为文档（调研报告、plan、review 结果、代码等）。
- 禁止依赖"上一轮对话的记忆"来传递信息，所有必要信息必须写入文件。

### 3. 最小化单个执行单元的职责

- 一个执行单元只做一件事：调研、写 plan、review plan、写代码、review 代码……
- 不要为了拆而拆。

### 4. 编排层只做调度，不做业务

- 外层编排（Bash 脚本或主对话）只负责：阶段判断、启动执行单元、检查产出物、决定下一步。
- 编排层根据产物完整性与机械门禁结果判断是否可续跑。

### 5. 质量优先的上下文管理

- 设计每个执行单元的输入时，只注入该阶段必需的最小上下文。
- 先判定命中模块，再读取对应文档和代码。

### 6. 容错与断点续跑

- 每个阶段完成后，必须形成可重新验证的产物与证据链。
- 检测到不完整或陈旧的产出物时，从可信 checkpoint 恢复并重新执行。

### 7. 原子化开发

- **Git Checkpoint**：外层编排保存当前工作区快照，失败时可回滚。
- **Test-as-Baseline**：编译 + 测试是主门禁，AI review 是辅助。
- **Fail-Fast**：编译不过不进 review。
- **Keep/Discard**：修复后测试指标不退步才保留。
- **Single-Fix**：每轮修复只聚焦一类问题。
- **Git 所有权边界**：Kimi 禁止执行任何 Git 命令或修改 HEAD、index、refs。

---

## 三级通道

auto-work 根据需求复杂度自动路由到不同通道。

| 维度 | S 级（Fast Track） | M 级（Standard Track） | L 级（Full Track） |
|------|-------------------|------------------------|-------------------|
| 适用场景 | 单文件改动、1-2 个函数 | 2-5 个文件、逻辑清晰 | 5+ 文件或多模块联动 |
| Plan 阶段 | 跳过，直接开发 | 单次生成 plan + 独立 reviewer 单轮审查 | plan 迭代（最多 10 轮） |
| 任务粒度 | 单任务 | 细粒度拆分（每任务 ≤3 实现文件、预计 ≤100 行） | 细粒度拆分 |
| 开发阶段 | 单次完成 | feature-develop-loop（最多 10 轮/任务） | feature-develop-loop（最多 16 轮/任务） |
| 提交方式 | 外层单次精确事务 | 外层逐任务精确事务，最终普通 push | 外层逐任务精确事务，最终普通 push |

---

## 参数解析

参数格式：`<version_id> <feature_name> [需求描述（剩余部分，可选）]`

1. **第一个词**：`version_id`（版本号，如 `v0.0.1`）
2. **第二个词**：`feature_name`（功能名称，如 `demo-feature`）
3. **剩余部分**（可选）：补充需求描述

**需求来源（按优先级合并）：**
1. 自动读取 `Docs/Version/{version_id}/{feature_name}/idea.md`（如果存在）
2. 用户传入的需求描述
3. 两者都存在时，`idea.md` 为基础需求，用户输入为补充说明
4. 两者都不存在时，使用 `AskUserQuestion` 让用户提供需求

解析完成后，设定：
- `VERSION_ID` = 版本 ID
- `FEATURE_NAME` = 功能名称
- `REQUIREMENT` = 合并后的需求描述文本
- `FEATURE_DIR` = `Docs/Version/{VERSION_ID}/{FEATURE_NAME}`

---

## 执行

### 步骤零：环境预检

调用 Bash：

```bash
bash .kimi/scripts/auto-work.sh "{VERSION_ID}" "{FEATURE_NAME}" "{用户输入的补充需求}"
```

脚本会检查：
- 当前目录是 Git 仓库
- 工作区干净（或有明确的 fast-track 运行时文件）
- 必要命令存在（git、bash、find、mktemp 等）
- 创建 `Docs/Version/{version_id}/{feature_name}/` 目录

### 阶段零：需求分类

- **research**（需要调研）：全新系统设计、需要技术选型、涉及不熟悉领域
- **direct**（直接开发）：Bug 修复、已有系统优化/扩展、需求明确且有参考实现
- 写入 `classification.txt`

### 阶段零-B：技术调研（仅 research 类型）

- 生成 `research-result.md`
- 调研后写入 `Docs/Research/{feature_name}/research-result.md`

### 阶段一：生成 feature.md

- 按合并后的完整需求生成结构化 `feature.md`
- 生成后检查 `## 备注` 章节：若有 `[待确认]` 项，暂停流程，向用户展示并等待确认

### 阶段二：Plan 迭代循环（输出 plan.md）

- 生成 `plan.md`
- 独立 reviewer 审查，输出 `plan-review-report.md`
- 修复直到收敛

### 阶段三：任务拆分

- 将 `plan.md` 拆分为细粒度独立任务
- 每个任务 = 一个独立功能点 = 一个外层精确发布事务
- 每个任务输出为 `tasks/task-NN.md`

### 阶段四：逐任务开发 + 外层精确发布

- 按 task 文件实现代码
- 自动编码 → **编译验证 + 单元测试** → Review → 修复 → 直到收敛
- 所有模型只修改允许的工作区文件，禁止执行 Git
- 机械门禁通过后，外层编排者以精确 delta 发布一个独立 commit

### 阶段四-C：验收门禁（Acceptance Gate）— 不可跳过

- 回读 `feature.md` 的每条 REQ 及其验收条件
- 输出 `acceptance-report.md`，标记每条 REQ 为 PASS/FAIL
- 只有 `ALL_REQ_ACCEPTED` 才进入阶段五和六

### 阶段五：生成模块文档（仅验收通过时执行）

- 基于实际代码生成架构总览、核心流程、关键文件索引
- 归档到 `Docs/Architecture/` 下对应模块目录

### 阶段六：外层普通 push（仅验收通过时执行）

- 所有任务完成且验收通过后，由外层编排者将 commit 推送到远程仓库
- 只允许普通 push，禁止 force push

---

## 注意事项

- 全程无人工干预，所有决策自主完成。
- 总进度日志：`{FEATURE_DIR}/auto-work-log.md`
- 任务清单：`{FEATURE_DIR}/tasks/README.md`
- 中断恢复：重新运行时只跳过证据完整的任务。
