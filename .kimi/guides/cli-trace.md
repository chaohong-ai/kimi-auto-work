# CLI Trace 指南

## 目的

记录每个执行阶段的输入、输出、耗时和退出状态，用于排障、复盘与上下文修复。

## 推荐落点

- 总进度日志：`Docs/Version/{version_id}/{feature_name}/auto-work-log.md`
- 阶段日志：`Docs/Version/{version_id}/{feature_name}/{stage}-log.md`
- trace 目录：`Docs/Version/{version_id}/{feature_name}/traces/`
- prompt 存档：`Docs/Version/{version_id}/{feature_name}/traces/prompts/`

## 每条记录至少包含

- 时间戳（UTC ISO 8601）
- 阶段名
- 输入文件路径
- 输出文件路径
- 门禁结果（pass/fail）
- 关键摘要（stdout/stderr 末尾片段）

## 示例

```markdown
## 2026-07-25T17:45:00Z - plan review

- input: Docs/Version/v0.0.1/demo/plan.md
- output: Docs/Version/v0.0.1/demo/plan-review-report.md
- gate: pass
- summary: 2 critical, 1 high; all fixed in round 2
```
