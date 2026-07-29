# 任务清单：git-server-setup

| 任务 | 内容 | 文件 | 状态 |
|------|------|------|------|
| task-01 | preflight.sh + 公共约定 | `scripts/gitlab-server/preflight.sh` | pending |
| task-02 | install.sh | `scripts/gitlab-server/install.sh` | pending |
| task-03 | setup-backup.sh | `scripts/gitlab-server/setup-backup.sh` | pending |
| task-04 | verify.sh + README | `scripts/gitlab-server/verify.sh`、`README.md` | pending |
| task-05 | 远端执行（阻塞于 SSH 凭据） | — | blocked |

执行顺序：task-01 → 02 → 03 → 04 →（本地验收门禁）→ task-05（凭据到位后）。
