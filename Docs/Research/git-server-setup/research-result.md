# 技术调研报告：GitLab CE 内部代码服务器

- 日期：2026-07-29
- 场景：公司内部代码仓库，单台 Ubuntu Server（内网 192.168.1.194），团队 20-50 人
- 状态：官方要求已核实；**远端机器实际配置勘查待 SSH 凭据到位后执行（见文末）**

## 1. 结论摘要

- 安装方式：**Omnibus Linux 包（apt）**，官方推荐、维护成本最低
- 包选择：**gitlab-ee**（无 license 时行为与 CE 完全一致，将来可平滑升级；官方默认示例即 ee）
- OS 要求：**Ubuntu 22.04 或 24.04 LTS**（20.04 已被新版 GitLab 移除支持）
- 硬件基线：官方推荐 8 vCPU / 16 GB；**8 GB 内存可运行**（需按 memory-constrained 调优），20-50 人团队 4-8 vCPU + 8-16 GB + 100 GB SSD 足够
- SSH：Omnibus **复用宿主机 sshd**（git 用户），无端口冲突，无需额外方案
- 加速：国内环境使用**清华 TUNA 镜像**手动配源（不用官方 curl 脚本）

## 2. 支持的 Ubuntu 版本

- 当前官方 Omnibus 支持：Ubuntu **22.04** 与 **24.04**；20.04 已移除。
- 来源：https://docs.gitlab.com/install/package/ubuntu/ ，https://docs.gitlab.com/administration/package_information/supported_os/

## 3. 硬件要求

- 官方单节点基线：8 vCPU / 16 GB RAM；最低可运行于 8 GB（需调低 Puma worker、Sidekiq 并发、可关 Prometheus）。
- 磁盘：应用约 40 GB + 仓库存储 + PostgreSQL 5-10 GB；建议 SSD、预留 100 GB+，避免 NFS。
- 来源：https://docs.gitlab.com/install/requirements/

## 4. 安装步骤（TUNA 镜像版，适用于本场景）

```bash
# 依赖
sudo apt update
sudo apt install -y curl openssh-server ca-certificates tzdata perl

# GitLab 官方 GPG 公钥（signed-by 方式，apt-key 已废弃）
curl -fsSL https://packages.gitlab.com/gpg.key | sudo gpg --dearmor -o /usr/share/keyrings/gitlab.gpg

# TUNA 仓库（jammy=22.04 / noble=24.04，按实际系统选择）
echo "deb [signed-by=/usr/share/keyrings/gitlab.gpg] https://mirrors.tuna.tsinghua.edu.cn/gitlab-ce/ubuntu <codename> main" \
  | sudo tee /etc/apt/sources.list.d/gitlab-ce.list

sudo apt update
sudo EXTERNAL_URL="http://192.168.1.194" apt install -y gitlab-ce
```

- `EXTERNAL_URL`：内网无域名，用 `http://192.168.1.194`；**不要写 https**（会触发 Let's Encrypt，内网不可行）。
- EE/CE 同一 codebase；TUNA 同时镜像 gitlab-ce 与 gitlab-ee。
- 来源：https://mirrors.tuna.tsinghua.edu.cn/help/gitlab-ce/ ，https://docs.gitlab.com/install/package/ubuntu/

## 5. 依赖与端口

- 依赖包：`curl openssh-server ca-certificates tzdata perl`；postfix 可选（内网走公司 SMTP 时不需要）。
- 端口：80（HTTP）、443（可选）、22（SSH，与系统 sshd 共享，git 用户）。
- UFW：`ufw allow 22/tcp && ufw allow 80/tcp`（443 可选）。
- 若宿主 sshd 挪到非标端口，需 `gitlab_rails['gitlab_shell_ssh_port']` + reconfigure。

## 6. 初始 root 密码

- 位于 `/etc/gitlab/initial_root_password`，**24 小时后自动删除**；首次登录立即修改。
- 错过可 `sudo gitlab-rake "gitlab:password:reset[root]"` 重置。

## 7. 备份

- `sudo gitlab-backup create`，默认输出 `/var/opt/gitlab/backups`。
- **不备份 `/etc/gitlab`（gitlab.rb + secrets），必须单独备份**，否则 2FA/CI 变量无法解密。
- 定时：`0 2 * * * /opt/gitlab/bin/gitlab-backup create CRON=1`；保留策略 `gitlab_rails['backup_keep_time']`（如 604800=7 天）。
- 恢复只能到**完全相同版本与类型（CE/EE）**。
- 来源：https://docs.gitlab.com/administration/backup_restore/backup_gitlab/

## 8. 风险与决策

| 事项 | 决策 | 理由 |
|------|------|------|
| 内存 < 8GB | 中止并提示扩容 | 官方下限 8GB，低于此无可靠运行经验 |
| Ubuntu 20.04 | 升级系统或改用旧版 GitLab（不推荐） | 新版无 focal 包 |
| HTTPS | 本阶段不启用 | 内网无域名/证书，Let's Encrypt 不可用；后续可用内部 CA 再开 |
| 邮件 | 本阶段不配 postfix/SMTP | 内网场景非必需，后续接公司 SMTP |
| 安装源 | TUNA 镜像 + 官方 GPG key | 国内直连 packages.gitlab.com 不稳定 |

## 9. 待办：远端环境勘查（阻塞于 SSH 凭据）

凭据到位后需确认：
- OS 版本（`lsb_release -ds`，须为 22.04/24.04）
- CPU / 内存 / 磁盘（`nproc`、`free -h`、`df -h`）
- 80/22 端口占用情况、UFW 状态
- sudo 权限
