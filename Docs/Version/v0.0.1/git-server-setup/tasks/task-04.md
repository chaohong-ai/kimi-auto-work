# task-04：verify.sh + README.md

- 对应 REQ：REQ-2/3/4/5 验收自动化、REQ-7
- 实现文件：`scripts/gitlab-server/verify.sh`、`scripts/gitlab-server/README.md`
- 依赖：task-03 完成

## verify.sh 检查项

每项输出 PASS/FAIL，任一 FAIL 则整体非 0 退出：

1. `gitlab-ctl status` 无 down/fail 组件
2. `gitlab-rake gitlab:check SANITIZE=true` 无 FAIL
3. `curl -sf http://127.0.0.1/users/sign_in` 返回 200
4. UFW active 且 22、80 为 ALLOW
5. root crontab 存在 gitlab-backup 条目
6. `/etc/gitlab/initial_root_password` 存在则 WARN 提示及时抄录（24h 过期）

`--full` 模式：额外手动执行一次 `gitlab-backup create CRON=1` 并确认 `/var/opt/gitlab/backups` 生成新 tar（覆盖 REQ-5 验收）。

## README.md 内容

- 执行顺序：preflight → install → setup-backup → verify [--full]
- 首次登录指引（initial_root_password、24h 过期、立即改密）
- 备份/恢复说明（含 /etc/gitlab 必须随备份、同版本恢复限制）
- 磁盘空间监控提示
- 常见问题：密码过期重置（gitlab-rake）、reconfigure、日志位置（/var/log/gitlab）

## 门禁

- `bash -n verify.sh` 通过
- shellcheck 无 error 级告警
- README 步骤与脚本实际行为一致
