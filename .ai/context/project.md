# 项目概览

> **占位符文件**：请在首次实际项目落地前补充真实内容。本文件是 `.ai/` 共享上下文中始终加载的核心文件，应保持精简。

## 项目名

`kimi`

## 一句话描述

基于 Kimi Code CLI 的 auto-work 工作流模板仓库。

## 技术栈

- 语言：待定（推荐 Go / TypeScript / Python 之一）
- 构建：待定
- 测试：待定
- 部署：待定

## 目录语义

```
.ai/          跨 agent 共享上下文
.kimi/        Kimi Code CLI 运行时（commands / scripts / guides / rules）
Docs/         项目文档、版本规划、架构文档
  Version/    按版本号组织的 feature 工作区
    {version_id}/
      {feature_name}/
        idea.md                 需求描述
        feature.md              结构化需求
        plan.md                 技术方案
        tasks/                  任务拆分
          README.md
          task-NN.md
        auto-work-log.md        总进度日志
        acceptance-report.md    验收报告
src/          源码（按项目实际调整）
tests/        测试（按项目实际调整）
```

## 领域隔离声明

本仓库目前为单领域模板仓库。当项目增长出多个领域时，请在本节补充领域边界，并创建对应的 `.ai/constitution/{domain}.md`。

## 关键约定

- 所有 AI 工作产物落在 `Docs/Version/{version_id}/{feature_name}/`。
- 源码变更必须通过编译/测试门禁。
- 禁止 AI 模型执行 Git 命令，提交由外层编排脚本或用户完成。
