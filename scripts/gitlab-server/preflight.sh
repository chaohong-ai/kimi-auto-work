#!/usr/bin/env bash
# preflight.sh — GitLab 服务器安装前置检查（REQ-1）
# 用法: bash preflight.sh
# 任一关键项不达标即以非 0 退出并打印原因；WARN 项仅提示不阻断。
set -euo pipefail

# ---------- 日志函数（scripts/gitlab-server 下所有脚本统一风格） ----------
log_info()  { echo "[INFO]  $*"; }
log_warn()  { echo "[WARN]  $*" >&2; }
log_error() { echo "[ERROR] $*" >&2; }

FAIL_COUNT=0
check_pass() { log_info "PASS: $*"; }
check_fail() { log_error "FAIL: $*"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

# ---------- 1. OS 版本：Ubuntu 22.04 (jammy) / 24.04 (noble) ----------
if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
else
    check_fail "无法读取 /etc/os-release，无法确认操作系统"
    ID="unknown"
    VERSION_ID="unknown"
fi
if [[ "${ID}" == "ubuntu" && ( "${VERSION_ID}" == "22.04" || "${VERSION_ID}" == "24.04" ) ]]; then
    check_pass "操作系统为 Ubuntu ${VERSION_ID}"
else
    check_fail "操作系统须为 Ubuntu 22.04/24.04，当前: ${ID} ${VERSION_ID}"
fi

# ---------- 2. 架构：amd64（TUNA gitlab 镜像仅提供 x86-64 包） ----------
arch="$(dpkg --print-architecture 2>/dev/null || echo unknown)"
if [[ "${arch}" == "amd64" ]]; then
    check_pass "架构为 amd64"
else
    check_fail "架构须为 amd64，当前: ${arch}"
fi

# ---------- 3. 内存：<8GB 中止；8-16GB 提示将触发低内存调优 ----------
mem_kb="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
min_kb=$((8 * 1024 * 1024))
tune_kb=$((16 * 1024 * 1024))
mem_gb="$(awk -v k="${mem_kb}" 'BEGIN {printf "%.1f", k/1024/1024}')"
if [[ "${mem_kb}" -lt "${min_kb}" ]]; then
    check_fail "内存不足 8GB（当前 ${mem_gb}GB），低于官方下限，请扩容后再安装"
else
    check_pass "内存 ${mem_gb}GB（≥8GB）"
    if [[ "${mem_kb}" -lt "${tune_kb}" ]]; then
        log_warn "内存 <16GB，install.sh 将自动应用低内存调优（puma worker=2、sidekiq 并发=10、关闭 prometheus 自监控）"
    fi
fi

# ---------- 4. 根分区可用磁盘 ≥60GB ----------
avail_kb="$(df -k / | awk 'NR==2 {print $4}')"
need_kb=$((60 * 1024 * 1024))
avail_gb="$(awk -v k="${avail_kb}" 'BEGIN {printf "%.1f", k/1024/1024}')"
if [[ "${avail_kb}" -ge "${need_kb}" ]]; then
    check_pass "根分区可用磁盘 ${avail_gb}GB（≥60GB）"
else
    check_fail "根分区可用磁盘仅 ${avail_gb}GB，需 ≥60GB"
fi

# ---------- 5. sudo 权限可用 ----------
if [[ "${EUID}" -eq 0 ]]; then
    SUDO=""
    check_pass "当前为 root 用户"
elif command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    SUDO="sudo"
    check_pass "sudo 权限可用（免密）"
elif command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
    check_pass "sudo 命令存在（执行安装脚本时可能提示输入密码）"
else
    SUDO=""
    check_fail "非 root 且未安装 sudo，无法提权执行安装"
fi

# ---------- 6. 端口 22/80 占用情况（仅报告，不阻断） ----------
# 非 root 时 ss 看不到他人进程名，优先用 sudo；进程名仍不可知时用 pgrep 佐证并降级措辞
port22="$(${SUDO} ss -tlnp 2>/dev/null | awk '$4 ~ /:22$/ {print; exit}')"
if [[ -z "${port22}" ]]; then
    log_warn "端口 22 当前无监听；install.sh 将安装 openssh-server"
elif [[ "${port22}" == *sshd* ]]; then
    check_pass "端口 22 由 sshd 监听（正常，GitLab 复用宿主机 sshd）"
elif [[ "${port22}" != *users:* ]]; then
    if pgrep -x sshd >/dev/null 2>&1; then
        check_pass "端口 22 有监听且 sshd 进程存在（无法确认进程名，权限不足）"
    else
        log_warn "端口 22 有监听，无法确认进程名（权限不足），且未检测到 sshd 进程: ${port22}"
    fi
else
    log_warn "端口 22 被非 sshd 进程占用: ${port22}"
fi

port80="$(${SUDO} ss -tlnp 2>/dev/null | awk '$4 ~ /:80$/ {print; exit}')"
if [[ -z "${port80}" ]]; then
    check_pass "端口 80 空闲"
elif [[ "${port80}" == *gitlab* || "${port80}" == *nginx* ]]; then
    check_pass "端口 80 已由 GitLab/nginx 监听（可能是重复执行）"
elif [[ "${port80}" != *users:* ]]; then
    log_warn "端口 80 有监听，无法确认进程名（权限不足），若为 GitLab/nginx 属正常: ${port80}"
else
    log_warn "端口 80 被非 GitLab 进程占用，安装后 GitLab 将无法绑定 80: ${port80}"
fi

# ---------- 汇总 ----------
if [[ "${FAIL_COUNT}" -gt 0 ]]; then
    log_error "前置检查未通过（${FAIL_COUNT} 项失败），请解决后再执行 install.sh"
    exit 1
fi
log_info "前置检查全部通过，可继续执行 install.sh"
