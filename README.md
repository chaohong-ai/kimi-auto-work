# Kimi Auto Work

Kimi 版本的 `auto-work` 工作流模板，灵感来自 [ai-auto-work](https://github.com/chaohong-ai/ai-auto-work)。

## 简介

本仓库提供一套面向 [Kimi Code CLI](https://www.moonshot.cn/) 的自动化工作流，覆盖从需求输入到代码交付的完整链路：

```
需求输入 → 分类 → 调研（可选） → feature.md → plan.md → 任务拆分 → 逐任务开发 → 验收 → 推送
```

核心设计原则：

- **独立上下文**：每个阶段尽量独立执行，减少上下文污染。
- **文档驱动**：阶段之间只通过持久化文档通信。
- **机械门禁优先**：编译/测试不通过，不进入 AI review。
- **AI 不执行 Git**：提交、推送由外层编排脚本或用户完成。
- **上下文修复**：同类错误反复出现时，优先沉淀到 `.ai/` 或 `.kimi/` 规则中。

## 目录结构

```
.ai/                    # 跨 agent 共享上下文
├── README.md
├── constitution.md     # 工程宪法
└── context/
    └── project.md      # 项目概览

.kimi-code/skills/   # 工作流命令（Kimi Code 原生 Skill）
├── auto-work/SKILL.md
├── fast-auto-work/SKILL.md
└── manual-work/SKILL.md

.kimi/                  # Kimi Code CLI 运行时层
├── README.md
├── constitution.md     # Kimi 专属代码约束
├── scripts/            # 编排脚本（环境预检/门禁）
│   ├── auto-work.sh
│   ├── fast-auto-work.sh
│   └── workflow-helpers.sh
├── guides/             # 使用指南
│   ├── cli-trace.md
│   └── context-repair.md
└── rules/              # 运行时规则
    └── shell-interactive.md

Docs/                   # 工作流产物与调研文档
├── init/
├── Research/           # 调研报告
└── Version/            # 各版本/需求的 feature、plan、任务与验收产物

scripts/gitlab-server/  # GitLab 服务器部署脚本（内网 Ubuntu 单机）
├── README.md
├── preflight.sh        # 前置检查
├── install.sh          # 安装 GitLab + UFW + 调优
├── setup-backup.sh     # 备份策略（保留 7 天，每日 02:00）
└── verify.sh           # 验收检查

AGENTS.md               # 通用 agent 入口
KIMI.md                 # Kimi 专属入口
README.md               # 本文件
```

## 快速开始

### 1. 完整工作流

适用于新功能、跨模块改动、需要方案设计与验收的场景。

```bash
bash .kimi/scripts/auto-work.sh v0.0.1 demo-feature "添加用户登录接口"
```

然后在 Kimi Code CLI 中运行 `/auto-work v0.0.1 demo-feature "添加用户登录接口"` 继续执行各阶段。

### 2. 快速小改

适用于 Bug 修复、小范围扩展（建议 ≤3 个实现文件）。

```bash
FAST_AUTO_WORK_COMMIT=1 bash .kimi/scripts/fast-auto-work.sh v0.0.1 demo-fix "修复空指针"
```

### 3. 人工主导

适用于需求尚不清晰、需要人工确认后再执行的场景。

在 Kimi Code CLI 中运行 `/manual-work v0.0.1 demo-feature "需求描述"`，由 Kimi 生成分类、`feature.md` 与 `plan.md`，人工确认后再决定是否进入开发。

## 三级通道

| 维度 | S 级（Fast Track） | M 级（Standard Track） | L 级（Full Track） |
|------|-------------------|------------------------|-------------------|
| 适用场景 | 单文件改动、1-2 个函数 | 2-5 个文件、逻辑清晰 | 5+ 文件或多模块联动 |
| Plan 阶段 | 跳过 | 单次生成 + review | 多轮迭代 |
| 开发阶段 | 单次完成 | 每任务迭代 | 每任务更多迭代 |
| 提交方式 | 单次精确事务 | 逐任务精确事务 | 逐任务精确事务 |

## 重要约束

- 禁止 Kimi 执行任何 Git 命令（add/commit/push/reset/checkout 等）。
- 禁止 Kimi 直接修改 `.git/` 内任何文件。
- 所有阶段产物落在 `Docs/Version/{version_id}/{feature_name}/`。
- 必须通过编译/测试门禁后才能进入 AI review 或提交。

## 附属工具：GitLab 服务器部署

`scripts/gitlab-server/` 提供一套幂等脚本，用于在内网 Ubuntu Server（22.04 / 24.04）上部署 GitLab（Omnibus 包）：

```bash
sudo bash preflight.sh        # 1. 前置检查
sudo bash install.sh          # 2. 安装 + 调优
sudo bash setup-backup.sh     # 3. 备份策略
sudo bash verify.sh           # 4. 验收
```

详见 `scripts/gitlab-server/README.md`。

## 贡献与维护

- 更新项目级规则时，先改 `.ai/`，再同步到 `.kimi/`。
- 发现上下文缺口时，参考 `.kimi/guides/context-repair.md` 沉淀规则。

## 许可证

待定（根据项目实际需求补充）。
