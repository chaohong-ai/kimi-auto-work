# Feature: git-server-setup（GitLab CE 内部代码服务器）

- 版本：v0.0.1
- 日期：2026-07-29
- 调研依据：`Docs/Research/git-server-setup/research-result.md`

## 背景

公司需要一台内部代码仓库服务器。目标机：远端 Ubuntu Server，内网 IP `192.168.1.194`，团队规模 20-50 人。方案选定为 GitLab CE（Omnibus 包，TUNA 镜像源）。

## 需求列表

### REQ-1：环境预检

在目标机执行预检，确认满足 GitLab 运行条件，不达标则中止并输出原因：

- OS 为 Ubuntu 22.04 或 24.04 LTS
- 内存 ≥ 8 GB（8-16 GB 标记为需调优；< 8 GB 中止）
- 磁盘可用 ≥ 60 GB（建议 100 GB+）
- 22/80 端口无异常占用（sshd 占用 22 为正常）
- 当前用户具备 sudo 权限

**验收**：`preflight.sh` 在达标机器上退出码 0；在不达标机器上非 0 并打印具体不达标项。

### REQ-2：GitLab Omnibus 安装

通过 TUNA 镜像源在目标机安装 GitLab（gitlab-ce 或 gitlab-ee 包），`EXTERNAL_URL=http://192.168.1.194`：

- 安装依赖：`curl openssh-server ca-certificates tzdata perl`
- 使用 GitLab 官方 GPG key + `signed-by` 方式配置 TUNA apt 源（按系统 codename：jammy/noble）
- 安装完成后 `gitlab-ctl status` 全部组件 run

**验收**：`curl -sf http://192.168.1.194/users/sign_in` 返回 200；`sudo gitlab-ctl status` 无 down/fail 组件；`sudo gitlab-rake gitlab:check SANITIZE=true` 无 FAIL。

### REQ-3：防火墙配置

UFW 放行 22/tcp、80/tcp（443 可选不开），并启用。

**验收**：`sudo ufw status` 显示 22、80 为 ALLOW，状态 active；内网另一台机器可访问 `http://192.168.1.194`。

### REQ-4：初始管理员凭据交付

安装后读取 `/etc/gitlab/initial_root_password`（24 小时过期）并安全交付给管理员，附首次登录后改密指引。

**验收**：root 账号可用初始密码登录 Web 界面；交付记录中不包含明文密码（仅告知获取路径/方式）。

### REQ-5：自动备份

- 每日 02:00 cron 执行 `gitlab-backup create CRON=1`
- `backup_keep_time = 604800`（保留 7 天）
- 同步备份 `/etc/gitlab` 配置目录（含 secrets）到备份目录旁的加密/受限目录

**验收**：`crontab -l` 存在备份任务；手动执行一次备份后 `/var/opt/gitlab/backups` 生成 tar 包；`/etc/gitlab` 有对应副本；`gitlab.rb` 中 `backup_keep_time` 已配置。

### REQ-6：内存受限调优（条件触发）

若目标机内存 < 16 GB，按官方 memory-constrained 文档调优：降低 Puma worker 数、Sidekiq 并发，关闭非必要监控组件。

**验收**：`gitlab.rb` 包含对应调优项并 reconfigure 成功；空闲内存占用明显下降（前后 `free -h` 对比记录）。

### REQ-7：可重复交付物

所有操作固化为本仓库脚本，可重复执行、幂等（重复运行不产生副作用）：

- `scripts/gitlab-server/preflight.sh` — 环境预检（REQ-1）
- `scripts/gitlab-server/install.sh` — 安装 + 防火墙 + 调优（REQ-2/3/6）
- `scripts/gitlab-server/setup-backup.sh` — 备份配置（REQ-5）
- `scripts/gitlab-server/verify.sh` — 安装后验证清单（REQ-2/3/4 验收自动化）
- `scripts/gitlab-server/README.md` — 使用说明与运维手册

**验收**：全部脚本 `bash -n` 通过；shellcheck（若可用）无 error 级告警；README 步骤与实际脚本一致。

## 非目标（Out of Scope）

- HTTPS / 域名 / 内部 CA（后续版本）
- SMTP 邮件通知（后续接公司 SMTP）
- LDAP/SSO 集成、CI Runner、高可用
- 远端推送本仓库（当前目录非 Git 仓库，用户已确认不初始化）

## 备注

- [待确认] SSH 登录用户名与一次性密码（用于配置密钥认证）：阻塞「远端实际执行」，不阻塞脚本开发与本地门禁。
- 执行方式：脚本在本仓库开发、本地静态门禁通过后，由编排层通过 SSH 在 192.168.1.194 上执行；远程执行属对外操作，执行前需用户确认凭据已就绪。
