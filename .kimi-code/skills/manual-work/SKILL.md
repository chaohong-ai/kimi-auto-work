---
name: manual-work
description: 人工主导的工作流：完成分类、调研、生成 feature.md 与 plan.md，由人工确认后进入开发
whenToUse: 当用户希望人工主导需求梳理和方案确认，不自动进入编码阶段时使用
argument-hint: <version_id> <feature_name> [需求描述]
---

## 适用场景

- 需求尚不清晰，需要人与 AI 共同梳理
- 方案需要人工确认后再执行
- 不希望自动进入编码阶段
- 对 `/auto-work` 全自动流程的中间产物进行审查

---

## 参数解析

参数格式：`<version_id> <feature_name> [需求描述（剩余部分，可选）]`

需求来源：

1. `Docs/Version/{version_id}/{feature_name}/idea.md`
2. 用户传入的补充需求
3. 两者都不存在时，使用 `AskUserQuestion` 让用户提供需求

---

## 执行流程

1. **环境预检**
   - 调用 `bash .kimi/scripts/auto-work.sh "{VERSION_ID}" "{FEATURE_NAME}" "{REQUIREMENT}"` 完成目录初始化
   - 检查工作区状态

2. **需求分类**
   - 判断 `research` / `direct`
   - 写入 `classification.txt`
   - 向用户展示分类结果并确认

3. **技术调研（如 research）**
   - 生成 `Docs/Research/{feature_name}/research-result.md`
   - 向用户展示调研摘要

4. **生成 feature.md**
   - 按需求生成结构化 `feature.md`
   - 如有 `[待确认]` 项，暂停并等待用户确认

5. **生成 plan.md**
   - 生成 `plan.md`
   - 输出 plan-review 建议（可选）
   - 暂停，等待用户确认后是否进入 `/auto-work` 开发阶段

---

## 产物

- `Docs/Version/{version_id}/{feature_name}/classification.txt`
- `Docs/Version/{version_id}/{feature_name}/feature.md`
- `Docs/Version/{version_id}/{feature_name}/plan.md`
- `Docs/Research/{feature_name}/research-result.md`（如需要调研）

---

## 注意事项

- `/manual-work` 不会自动执行 Git 命令或提交代码。
- 用户确认后，可继续使用 `/auto-work {version_id} {feature_name}` 进入自动开发阶段。
- 若用户想手动开发，可直接基于 `plan.md` 开始编码。
