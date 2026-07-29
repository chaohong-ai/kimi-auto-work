# task-02：install.sh

- 对应 REQ：REQ-2、REQ-3、REQ-6
- 实现文件：`scripts/gitlab-server/install.sh`
- 预计规模：≤150 行
- 依赖：task-01 完成（沿用其风格约定）

## 内容

- 头部可配置变量：`EXTERNAL_URL=http://192.168.1.194`、`GITLAB_PACKAGE=gitlab-ee`、`USE_OFFICIAL_REPO=0`
- 步骤：
  1. 安装依赖 `curl openssh-server ca-certificates tzdata perl`
  2. GPG key：`/usr/share/keyrings/gitlab.gpg` 已存在则跳过；否则下载（重试 3 次），失败提示人工预置后退出非 0
  3. 按 `lsb_release -cs` 写 TUNA 源（jammy/noble，其余报错；`USE_OFFICIAL_REPO=1` 时用官方源）
  4. 未安装 `${GITLAB_PACKAGE}` 则 `EXTERNAL_URL=... apt install`；已安装则跳过
  5. UFW：先 `ufw allow 22/tcp`，再 `ufw allow 80/tcp`，最后 `ufw --force enable`（已 active 则跳过 enable）
  6. 内存 < 16 GB：向 `/etc/gitlab/gitlab.rb` 写入 `# >>> git-server-setup managed` 标记块（puma worker_processes=2、sidekiq concurrency、prometheus 自监控关闭），内容比对一致则跳过，变更才 `gitlab-ctl reconfigure`
- 全程幂等，重复执行无副作用

## 门禁

- `bash -n install.sh` 通过
- shellcheck 无 error 级告警
