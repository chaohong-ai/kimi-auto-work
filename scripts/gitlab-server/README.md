# GitLab 服务器部署脚本

面向内网单台 Ubuntu Server（192.168.1.194）的 GitLab（Omnibus 包）部署与运维脚本。
全部脚本幂等，可重复执行；目标系统为 Ubuntu 22.04 / 24.04（amd64）。

## 执行顺序

在目标机器上以 root（或 sudo）按序执行：

```bash
sudo bash preflight.sh        # 1. 前置检查：OS/架构/内存/磁盘/端口/sudo
sudo bash install.sh          # 2. 安装 GitLab（TUNA 镜像）+ UFW + 低内存调优
sudo bash setup-backup.sh     # 3. 备份策略：保留 7 天 + 每日 02:00 cron
sudo bash verify.sh           # 4. 验收检查
sudo bash verify.sh --full    # 4+. 完整验收（额外手动执行一次备份并确认产物）
```

- `preflight.sh` 任一关键项不达标会非 0 退出，此时不要继续安装。
- `install.sh` 首次安装与 `reconfigure` 可能各耗时 5-10 分钟，SSH 会话建议配置 `ServerAliveInterval` 保持连接。
- 可配置项集中在 `install.sh` 头部变量（`EXTERNAL_URL`、`GITLAB_PACKAGE`、`USE_OFFICIAL_REPO`），可用同名环境变量覆盖；TUNA 不可达时用 `USE_OFFICIAL_REPO=1` 回退官方源。

## 首次登录

1. 初始 root 密码位于 `/etc/gitlab/initial_root_password`，**安装 24 小时后自动删除**。
2. 密码路径通过受限渠道告知管理员，不要在群聊/工单中传播明文。
3. 浏览器访问 `http://192.168.1.194`，以 `root` + 初始密码登录后**立即修改密码**。
4. 错过 24 小时窗口可重置：`sudo gitlab-rake "gitlab:password:reset[root]"`。

## 备份与恢复

- 每日 02:00 由 root crontab 执行：`gitlab-backup create CRON=1`，随后将 `/etc/gitlab` 复制到 `/var/opt/gitlab/backups/config/`。
- 备份产物：`/var/opt/gitlab/backups/*_gitlab_backup.tar`，保留 7 天（`backup_keep_time=604800`）。
- **`gitlab-backup` 不包含 `/etc/gitlab`（gitlab.rb 与 secrets）**，恢复时必须连同配置副本一起还原，否则 2FA、CI 变量等加密数据无法解密。
- 恢复只能到**完全相同的 GitLab 版本与类型（CE/EE）**，升级前请先确认有可恢复的同版本备份。

## 磁盘空间监控

- 每日备份会持续占用磁盘，建议将 `df -h /` 纳入监控（可用空间 <20% 告警）。
- 若空间紧张，可调小 `setup-backup.sh` 中的 `BACKUP_KEEP_TIME` 后重跑该脚本（幂等，仅变更时触发 reconfigure）。

## 常见问题

- **初始密码已过期/丢失**：`sudo gitlab-rake "gitlab:password:reset[root]"`
- **修改 gitlab.rb 后生效**：`sudo gitlab-ctl reconfigure`（本套脚本对 gitlab.rb 的修改集中在 `# >>> git-server-setup managed` 标记块内，请勿手工编辑块内内容）
- **查看日志**：`/var/log/gitlab/`（总览可用 `sudo gitlab-ctl tail`）
- **组件异常**：`sudo gitlab-ctl status` 查看， `sudo gitlab-ctl restart <组件>` 重启
- **TUNA 镜像不可达**：`sudo USE_OFFICIAL_REPO=1 bash install.sh` 回退官方源
- **修改 EXTERNAL_URL**：已完成安装的实例上重跑 install.sh 不会更新 external_url（安装步骤因已安装而跳过）；需手工修改 `/etc/gitlab/gitlab.rb` 中的 `external_url` 后执行 `sudo gitlab-ctl reconfigure`
