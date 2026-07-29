# task-05：远端执行（阻塞于 SSH 凭据）

- 对应 REQ：REQ-2/3/4/5/6 的远端实际落地与证据收集
- 前置条件：用户提供 192.168.1.194 的 SSH 登录用户名 + 一次性密码（或已自行配好免密）

## 内容

1. 配置密钥认证（生成 ed25519 密钥对 → ssh-copy-id → BatchMode 验证免密）
2. scp `scripts/gitlab-server/` 至目标机
3. 按序执行：preflight → install → setup-backup → verify --full（reconfigure 阶段预计 5-10 分钟，SSH ServerAliveInterval 保活）
4. 收集证据：各脚本输出、verify 结果、调优前后 `free -h` 对比（REQ-6 触发时）
5. REQ-4 交付：初始密码路径通过受限渠道告知管理员，证据中不出现明文密码

## 注意

- 属对外操作，执行前再次与用户确认
- 凭据未到位前，acceptance-report.md 中相关 REQ 标记 BLOCKED 而非 PASS
