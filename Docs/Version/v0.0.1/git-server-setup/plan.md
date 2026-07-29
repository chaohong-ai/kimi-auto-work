# Plan: git-server-setup（GitLab CE 内部代码服务器）

- 依据：`feature.md`、`Docs/Research/git-server-setup/research-result.md`、`plan-review-report.md`（评审修订版）
- 通道：M（Standard Track），单次 plan + 独立 reviewer 单轮审查（已完成，修订后 APPROVE）

## 总体策略

全部操作固化为本仓库 `scripts/gitlab-server/` 下的幂等 Bash 脚本；本地完成开发 + 静态门禁（`bash -n`、shellcheck），凭据就绪后经 SSH 在 192.168.1.194 上按序执行 `preflight → install → setup-backup → verify`。

设计要点：
- **幂等**：每个脚本重复执行安全（已装的包跳过、已写的配置用标记块内容比对、cron 先查后加、仅实际变更时才 `gitlab-ctl reconfigure`）。
- **Fail-Fast**：`set -euo pipefail`，预检不过不安装。
- **可配置**：目标参数（EXTERNAL_URL、包名、备份保留期）集中在脚本头部变量，默认值匹配本场景。
- **最小依赖**：只用 Ubuntu 自带工具 + apt 仓库内容，不引入 Ansible 等额外工具链。

## 交付物

| 文件 | 对应 REQ | 说明 |
|------|----------|------|
| `scripts/gitlab-server/preflight.sh` | REQ-1 | OS/架构/内存/磁盘/端口/sudo 检查，不达标非 0 退出 |
| `scripts/gitlab-server/install.sh` | REQ-2/3/6 | 依赖 + TUNA 源 + 安装 gitlab-ee + UFW + 低内存调优（<16GB 自动触发） |
| `scripts/gitlab-server/setup-backup.sh` | REQ-5 | gitlab.rb 保留策略 + 每日 cron + /etc/gitlab 副本 |
| `scripts/gitlab-server/verify.sh` | REQ-2/3/4/5 验收 | gitlab-ctl status、gitlab:check、HTTP 200、UFW、cron、初始密码提示；`--full` 加跑手动备份 |
| `scripts/gitlab-server/README.md` | REQ-7 | 使用顺序、运维手册、故障处理 |

包选择：默认 **gitlab-ee**（无 license 时行为与 CE 完全一致，将来可平滑升级；TUNA 同步镜像 gitlab-ee 仓库），头部变量 `GITLAB_PACKAGE` 可切回 gitlab-ce。

## 任务拆分

### task-01：preflight.sh + 公共约定
- 实现 REQ-1 全部检查项 + 架构检查（`dpkg --print-architecture` 须为 amd64，TUNA gitlab 镜像仅 x86-64）
- 统一脚本风格：`set -euo pipefail`、日志函数（INFO/WARN/ERROR）、root/sudo 检测
- 门禁：`bash -n` + shellcheck

### task-02：install.sh
- 依赖安装；GPG key：已存在则跳过，否则下载（重试 3 次），`signed-by` 方式配源
- 按 `lsb_release -cs` 生成 TUNA 源（jammy/noble 之外报错）
- `EXTERNAL_URL="http://192.168.1.194" apt install ${GITLAB_PACKAGE}`（默认 gitlab-ee）；已安装则跳过安装仅确保配置
- UFW：先 `ufw allow 22/tcp` 再放行 80，最后 `ufw --force enable`（避免 SSH 断连；已启用则不重复）
- 内存 < 16 GB 时写入调优标记块到 `/etc/gitlab/gitlab.rb`（puma worker_processes、sidekiq concurrency、关闭 prometheus 自监控）
- 幂等：调优块用 `# >>> git-server-setup managed` 标记注释包裹，内容比对，仅变更时 `gitlab-ctl reconfigure`

### task-03：setup-backup.sh
- `/etc/gitlab/gitlab.rb` 标记块注入/更新 `gitlab_rails['backup_keep_time'] = 604800`（内容比对，仅变更时 reconfigure）
- root crontab 写入每日 02:00 备份 + `/etc/gitlab` 副本（先 grep 精确匹配去重）
- 创建 `/var/opt/gitlab/backups/config/`（权限 700），cron 命令串联合配置备份

### task-04：verify.sh + README.md
- 检查项：`gitlab-ctl status` 无 down；`gitlab-rake gitlab:check SANITIZE=true` 无 FAIL；`curl -sf http://127.0.0.1/users/sign_in`；UFW 22/80 ALLOW 且 active；crontab 备份项存在；`initial_root_password` 存在则提示及时抄录
- `--full` 模式：额外手动执行一次 `gitlab-backup create CRON=1` 并确认 tar 生成（覆盖 REQ-5 验收）
- 输出 PASS/FAIL 汇总，任一项 FAIL 则非 0 退出
- README：执行顺序、首次登录指引、备份/恢复说明、磁盘空间监控提示、常见问题（密码过期重置、reconfigure、日志位置）

### task-05：远端执行（阻塞于 SSH 凭据）
- 凭据就绪后：配置密钥认证 → scp 脚本 → 按序执行 → 收集 verify 输出作为验收证据
- REQ-4 交付流程：初始密码路径通过受限渠道告知管理员，验收证据中不出现明文密码；REQ-6 调优前后 `free -h` 对比写入验收记录
- 属对外操作，执行前再次与用户确认

## 门禁与验收

- 本地门禁（每个 task）：`bash -n` 全部脚本；shellcheck 无 error（若环境无 shellcheck 则记录跳过）
- 功能验收：在 192.168.1.194 上执行 verify.sh 全 PASS（task-05 完成时）
- 验收门禁：对照 feature.md REQ-1~7 输出 acceptance-report.md；REQ-2/3/4/5/6 的实际远端证据依赖 task-05，凭据未到位前标记为 BLOCKED 而非 PASS

## 风险与对策

| 风险 | 对策 |
|------|------|
| 目标机为 20.04 或内存 <8GB 或非 x86-64 | preflight 直接中止，plan 不兼容旧系统/其他架构 |
| TUNA 源不可达 | install.sh 保留官方源回退变量 `USE_OFFICIAL_REPO=1` |
| GPG key（packages.gitlab.com）下载失败 | 已存在则跳过；下载重试 3 次；仍失败时提示人工预置 `/usr/share/keyrings/gitlab.gpg` 后重跑 |
| reconfigure 耗时长（5-10 分钟） | 脚本提示预期耗时；仅配置实际变更时触发；SSH 保持连接（ServerAliveInterval） |
| SSH 会话上 `ufw enable` 断连 | 先放行 22 再 enable，使用 `ufw --force enable` |
| crontab 重复条目 | grep 精确匹配去重后再追加 |
| gitlab.rb 被手工改乱 | 调优/备份配置均用 `# >>> git-server-setup managed` 标记块管理，内容比对后整体替换 |
| 备份目录撑满磁盘 | 保留期 7 天；README 加入空间监控提示（df 告警阈值建议） |
