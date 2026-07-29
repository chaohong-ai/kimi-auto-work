# task-03：setup-backup.sh

- 对应 REQ：REQ-5
- 实现文件：`scripts/gitlab-server/setup-backup.sh`
- 预计规模：≤100 行
- 依赖：task-02 完成（GitLab 已安装）

## 内容

- 前置检查：`/etc/gitlab/gitlab.rb` 存在，否则报错退出
- 向 `gitlab.rb` 标记块注入 `gitlab_rails['backup_keep_time'] = 604800`（与 task-02 同一标记块管理函数，内容比对，仅变更时 reconfigure）
- 创建 `/var/opt/gitlab/backups/config/`（权限 700）
- root crontab 写入每日 02:00 任务：先 `gitlab-backup create CRON=1`，成功后 `cp -a /etc/gitlab` 到 config 副本目录；追加前 grep 精确匹配去重
- 输出手动验证方法提示

## 门禁

- `bash -n setup-backup.sh` 通过
- shellcheck 无 error 级告警
