#!/usr/bin/env bash
# verify.sh — GitLab 部署验收检查（REQ-2/3/4/5 验收自动化）
# 用法: sudo bash verify.sh [--full]
#   默认模式: 组件状态 / gitlab:check / HTTP / UFW / cron / 初始密码提示
#   --full  : 额外手动执行一次 gitlab-backup create CRON=1 并确认新 tar 生成
# 每项输出 PASS/FAIL，任一 FAIL 则整体以非 0 退出。
set -euo pipefail

FULL_MODE=0
if [[ "${1:-}" == "--full" ]]; then
    FULL_MODE=1
elif [[ -n "${1:-}" ]]; then
    echo "用法: sudo bash verify.sh [--full]" >&2
    exit 2
fi

# ---------- 日志函数（scripts/gitlab-server 下所有脚本统一风格） ----------
log_info()  { echo "[INFO]  $*"; }
log_warn()  { echo "[WARN]  $*" >&2; }
log_error() { echo "[ERROR] $*" >&2; }

PASS_COUNT=0
FAIL_COUNT=0
check_pass() { log_info "PASS: $*"; PASS_COUNT=$((PASS_COUNT + 1)); }
check_fail() { log_error "FAIL: $*"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

# ---------- 提权方式 ----------
if [[ "${EUID}" -eq 0 ]]; then
    SUDO=""
elif command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
else
    log_error "需要 root 或 sudo 权限执行本脚本"
    exit 1
fi

# ---------- 1. gitlab-ctl status：无 down/fail 组件 ----------
status_out="$(${SUDO} gitlab-ctl status 2>&1)" && status_rc=0 || status_rc=$?
if [[ "${status_rc}" -eq 0 ]] && ! grep -qE '^(down|fail):' <<< "${status_out}"; then
    check_pass "gitlab-ctl status 全部组件运行正常"
else
    check_fail "gitlab-ctl status 存在异常组件（rc=${status_rc}）:"
    echo "${status_out}" >&2
fi

# ---------- 2. gitlab-rake gitlab:check SANITIZE=true：无 FAIL ----------
log_info "执行 gitlab-rake gitlab:check SANITIZE=true（耗时约 1-2 分钟）"
rake_out="$(${SUDO} gitlab-rake gitlab:check SANITIZE=true 2>&1)" && rake_rc=0 || rake_rc=$?
if [[ "${rake_rc}" -eq 0 ]] && ! grep -qiE '\bfail' <<< "${rake_out}"; then
    check_pass "gitlab:check 无 FAIL 项"
else
    check_fail "gitlab:check 存在失败项（rc=${rake_rc}），完整输出如下:"
    echo "${rake_out}" >&2
fi

# ---------- 3. HTTP 登录页可访问 ----------
if curl -sf -o /dev/null -w '%{http_code}' http://127.0.0.1/users/sign_in | grep -qx '200'; then
    check_pass "http://127.0.0.1/users/sign_in 返回 200"
else
    check_fail "http://127.0.0.1/users/sign_in 未返回 200（GitLab 可能仍在启动，可稍后重试）"
fi

# ---------- 4. UFW active 且 22、80 为 ALLOW ----------
ufw_out="$(${SUDO} ufw status 2>&1)" && ufw_rc=0 || ufw_rc=$?
if [[ "${ufw_rc}" -eq 0 ]] \
    && grep -q "^Status: active" <<< "${ufw_out}" \
    && grep -qE '^22/tcp[[:space:]]+ALLOW' <<< "${ufw_out}" \
    && grep -qE '^80/tcp[[:space:]]+ALLOW' <<< "${ufw_out}"; then
    check_pass "UFW active 且 22/tcp、80/tcp 均为 ALLOW"
else
    check_fail "UFW 状态不满足（须 active 且放行 22/80）:"
    echo "${ufw_out}" >&2
fi

# ---------- 5. root crontab 存在 gitlab-backup 条目 ----------
if ${SUDO} crontab -l 2>/dev/null | grep -qF 'gitlab-backup create'; then
    check_pass "root crontab 存在 gitlab-backup 备份条目"
else
    check_fail "root crontab 缺少 gitlab-backup 备份条目，请执行 setup-backup.sh"
fi

# ---------- 6. /etc/gitlab 配置副本（REQ-5 验收项） ----------
# 副本由每日 02:00 cron 产生，cron 首次执行前缺失仅 WARN；--full 模式会立即生成并升级为 FAIL
if [[ -f /var/opt/gitlab/backups/config/gitlab.rb ]]; then
    check_pass "/etc/gitlab 配置副本存在: /var/opt/gitlab/backups/config/gitlab.rb"
else
    log_warn "/var/opt/gitlab/backups/config/gitlab.rb 尚不存在：配置副本由每日 cron 首次执行后产生（--full 模式将立即生成并按 FAIL 检查）"
fi

# ---------- 7. 初始 root 密码提示（WARN，不影响退出码） ----------
if [[ -f /etc/gitlab/initial_root_password ]]; then
    log_warn "/etc/gitlab/initial_root_password 仍存在：请立即通过受限渠道抄录并首次登录改密，该文件 24 小时后自动删除"
fi

# ---------- 8. --full 模式：手动备份并确认新 tar 生成 + 配置副本（REQ-5 验收） ----------
if [[ "${FULL_MODE}" -eq 1 ]]; then
    log_info "--full 模式：执行手动备份 gitlab-backup create CRON=1（耗时较长）"
    backup_start="$(date +%s)"
    if ${SUDO} gitlab-backup create CRON=1; then
        new_tar="$(find /var/opt/gitlab/backups -maxdepth 1 -name '*_gitlab_backup.tar' -newermt "@${backup_start}" 2>/dev/null | head -n 1)"
        if [[ -n "${new_tar}" ]]; then
            check_pass "手动备份成功，新备份文件: ${new_tar}"
        else
            check_fail "备份命令成功但未在 /var/opt/gitlab/backups 发现新 tar 文件"
        fi
        # 同步生成 /etc/gitlab 配置副本，并升级为 FAIL 级检查
        ${SUDO} install -d -m 700 /var/opt/gitlab/backups/config
        ${SUDO} cp -a /etc/gitlab/. /var/opt/gitlab/backups/config/
        if [[ -f /var/opt/gitlab/backups/config/gitlab.rb ]]; then
            check_pass "--full: /etc/gitlab 配置副本已生成（/var/opt/gitlab/backups/config/）"
        else
            check_fail "--full: /etc/gitlab 配置副本生成失败"
        fi
    else
        check_fail "gitlab-backup create CRON=1 执行失败"
    fi
fi

# ---------- 汇总 ----------
log_info "验收结果: PASS=${PASS_COUNT} FAIL=${FAIL_COUNT}"
if [[ "${FAIL_COUNT}" -gt 0 ]]; then
    log_error "存在未通过的检查项"
    exit 1
fi
log_info "全部检查通过"
