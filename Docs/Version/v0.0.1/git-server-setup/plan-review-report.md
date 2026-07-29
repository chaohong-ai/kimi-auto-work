# Plan Review Report: git-server-setup

- 评审对象：plan.md（初版）
- 评审方式：独立 reviewer 单轮（M 通道）
- 结论：**REVISE → 修订后 APPROVE**（无 blocker，2 项 major 已修复，6 项 minor 全部采纳）

## Major 及处置

1. **verify.sh 缺少 REQ-2 验收强制项 `gitlab-rake gitlab:check SANITIZE=true`**
   → 已加入 task-04 检查清单，FAIL 计入非 0 退出。
2. **GPG key 下载是未覆盖的网络单点**
   → install.sh 改为：key 已存在则跳过下载；下载带重试（3 次）；风险表补充「key 不可达时人工预置 `/usr/share/keyrings/gitlab.gpg`」。

## Minor 及处置（全部采纳）

1. REQ-4 交付落点：task-05 明确交付流程（受限渠道告知路径，验收证据不含明文密码）。
2. verify.sh 增加 `--full` 模式（手动跑一次备份验证 tar 生成）；REQ-6 内存前后对比写入验收记录。
3. reconfigure 改为标记块内容比对、仅变更时触发，保证幂等语义。
4. 风险表补充：SSH 会话上 `ufw enable` 断连风险（先放行 22、`ufw --force enable`）；备份目录撑满磁盘风险（README 加空间监控提示）。
5. preflight 增加 `dpkg --print-architecture` 检查（TUNA gitlab-ce 仅 x86-64）。
6. 默认包改为 **gitlab-ee**（无 license 即等于 CE，便于将来平滑升级；TUNA 同步镜像 ee 仓库），变量可切回 ce。

## 修订后结论

plan.md 修订版覆盖 REQ-1~7，技术细节与调研一致，幂等设计可信，风险表完备。**APPROVE，进入任务拆分与开发。**
