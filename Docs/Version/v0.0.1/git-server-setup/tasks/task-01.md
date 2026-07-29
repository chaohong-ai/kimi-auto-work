# task-01：preflight.sh + 公共约定

- 对应 REQ：REQ-1
- 实现文件：`scripts/gitlab-server/preflight.sh`
- 预计规模：≤120 行

## 内容

- 统一风格约定（后续所有脚本遵循）：`set -euo pipefail`、`log_info/log_warn/log_error` 函数、sudo 检测
- 检查项（任一不达标即非 0 退出并打印原因）：
  1. OS 为 Ubuntu 22.04（jammy）或 24.04（noble）
  2. 架构为 amd64（`dpkg --print-architecture`）
  3. 内存 ≥ 8 GB（<8 中止；8-16 输出 WARN 提示将触发调优）
  4. 根分区可用磁盘 ≥ 60 GB
  5. sudo 权限可用
  6. 端口 22/80 占用情况报告（sshd 占 22 正常；80 被非 GitLab 进程占用则 WARN）

## 门禁

- `bash -n preflight.sh` 通过
- shellcheck 无 error 级告警（环境无 shellcheck 则记录跳过）
