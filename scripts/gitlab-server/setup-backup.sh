#!/usr/bin/env bash
# setup-backup.sh — 配置 GitLab 每日备份（REQ-5，幂等）
# 用法: sudo bash setup-backup.sh
# 内容：gitlab.rb 备份保留策略（标记块管理）+ 每日 02:00 cron 备份
#       + /etc/gitlab 配置副本（gitlab-backup 不含配置/secret，必须单独备份）
set -euo pipefail

# ---------- 可配置变量 ----------
BACKUP_KEEP_TIME="${BACKUP_KEEP_TIME:-604800}"   # 备份保留秒数，默认 7 天
CONFIG_BACKUP_DIR="/var/opt/gitlab/backups/config"
CRON_LINE="0 2 * * * /opt/gitlab/bin/gitlab-backup create CRON=1 && cp -a /etc/gitlab/. ${CONFIG_BACKUP_DIR}/"
GITLAB_RB="/etc/gitlab/gitlab.rb"

# gitlab.rb 受管标记块（与 install.sh 共用同一约定）
MANAGED_BEGIN="# >>> git-server-setup managed"
MANAGED_END="# <<< git-server-setup managed"

# ---------- 日志函数（scripts/gitlab-server 下所有脚本统一风格） ----------
log_info()  { echo "[INFO]  $*"; }
log_warn()  { echo "[WARN]  $*" >&2; }
log_error() { echo "[ERROR] $*" >&2; }

# ---------- 提权方式 ----------
if [[ "${EUID}" -eq 0 ]]; then
    SUDO=""
elif command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
else
    log_error "需要 root 或 sudo 权限执行本脚本"
    exit 1
fi

# ---------- 前置检查：GitLab 已安装 ----------
if [[ ! -f "${GITLAB_RB}" ]]; then
    log_error "${GITLAB_RB} 不存在，请先执行 install.sh 完成 GitLab 安装"
    exit 1
fi

# 更新 gitlab.rb 中的受管标记块（与 install.sh 同一实现，保持两份拷贝一致）：
#   参数1: 配置文件路径；其余参数: 需要确保存在的配置行（key = value 形式）
# 行为：保留块内其它 key 的行，替换/追加本次传入的 key；
# 输出 CHANGED（已写入变更）或 UNCHANGED（内容一致未动）。
update_managed_block() {
    local file="$1"; shift
    local -a new_lines=("$@")
    local -a keys=() kept=()
    local line k skip

    for line in ${new_lines[@]+"${new_lines[@]}"}; do
        keys+=("${line%%=*}")
    done

    # 提取现有块内容，剔除本次要接管的 key
    if grep -qF "${MANAGED_BEGIN}" "${file}" 2>/dev/null; then
        while IFS= read -r line; do
            [[ -z "${line}" ]] && continue
            skip=0
            for k in ${keys[@]+"${keys[@]}"}; do
                if [[ "${line%%=*}" == "${k}" ]]; then skip=1; break; fi
            done
            [[ "${skip}" -eq 0 ]] && kept+=("${line}")
        done < <(sed -n "/^${MANAGED_BEGIN}\$/,/^${MANAGED_END}\$/p" "${file}" | sed '1d;$d')
    fi

    # 比对前对块内中间行（标记行除外）做 LC_ALL=C sort 归一，
    # 避免多脚本交替执行时行序差异被误判为变更而反复触发 reconfigure
    local current_middle desired_middle
    current_middle="$(sed -n "/^${MANAGED_BEGIN}\$/,/^${MANAGED_END}\$/p" "${file}" 2>/dev/null | sed '1d;$d' | LC_ALL=C sort)"
    desired_middle="$(printf '%s\n' ${kept[@]+"${kept[@]}"} ${new_lines[@]+"${new_lines[@]}"} | LC_ALL=C sort)"

    if grep -qF "${MANAGED_BEGIN}" "${file}" 2>/dev/null && [[ "${current_middle}" == "${desired_middle}" ]]; then
        echo "UNCHANGED"
        return 0
    fi

    # 删除旧块；写入统一为排序后的规范顺序，保证多次执行结果确定
    local desired_block
    desired_block="$(printf '%s\n' "${MANAGED_BEGIN}"; printf '%s\n' "${desired_middle}"; printf '%s\n' "${MANAGED_END}")"
    if grep -qF "${MANAGED_BEGIN}" "${file}" 2>/dev/null; then
        sed -i "/^${MANAGED_BEGIN}\$/,/^${MANAGED_END}\$/d" "${file}"
    fi
    # 仅当文件末行非空时补一个空行分隔，避免反复变更在文件尾部累积空行
    if [[ -s "${file}" ]] && [[ -n "$(tail -n 1 "${file}")" ]]; then
        printf '\n' >> "${file}"
    fi
    printf '%s\n' "${desired_block}" >> "${file}"
    echo "CHANGED"
}

# ---------- 1. gitlab.rb 注入备份保留策略（内容比对，仅变更时 reconfigure） ----------
block_result="$(update_managed_block "${GITLAB_RB}" \
    "gitlab_rails['backup_keep_time'] = ${BACKUP_KEEP_TIME}")"
if [[ "${block_result}" == "CHANGED" ]]; then
    log_info "gitlab.rb 备份保留策略已变更（keep_time=${BACKUP_KEEP_TIME}s），执行 gitlab-ctl reconfigure（可能耗时 5-10 分钟）"
    ${SUDO} gitlab-ctl reconfigure
else
    log_info "备份保留策略无变化（keep_time=${BACKUP_KEEP_TIME}s），跳过 reconfigure"
fi

# ---------- 2. 创建配置副本目录（权限 700） ----------
${SUDO} install -d -m 700 "${CONFIG_BACKUP_DIR}"
log_info "配置副本目录就绪: ${CONFIG_BACKUP_DIR}（700）"

# ---------- 3. 写入 root crontab（grep -F 精确去重后重写） ----------
if ${SUDO} crontab -l 2>/dev/null | grep -qxF "${CRON_LINE}"; then
    log_info "crontab 备份条目已存在，跳过"
else
    # 按特征剔除所有含 gitlab-backup create 的旧条目（含历史时间/命令变体），再追加标准行
    { { ${SUDO} crontab -l 2>/dev/null || true; } | { grep -vF 'gitlab-backup create' || true; }; echo "${CRON_LINE}"; } | ${SUDO} crontab -
    log_info "已写入 root crontab: ${CRON_LINE}"
fi

# ---------- 4. 手动验证提示 ----------
log_info "setup-backup.sh 执行完成。手动验证方法："
log_info "  1) 立即手动备份: sudo gitlab-backup create CRON=1"
log_info "  2) 确认产物:     ls -lh /var/opt/gitlab/backups/*_gitlab_backup.tar"
log_info "  3) 确认 cron:    sudo crontab -l | grep gitlab-backup"
log_info "  4) 或直接执行:   sudo bash verify.sh --full"
