#!/usr/bin/env bash
# install.sh — 安装 GitLab（TUNA 镜像，全程幂等，REQ-2/3/6）
# 用法: sudo bash install.sh
# 重复执行无副作用：已装的包跳过、已写的源/key 跳过、调优配置做内容比对，
# 仅实际变更时才 gitlab-ctl reconfigure。
set -euo pipefail

# ---------- 可配置变量（默认值匹配本场景，可用同名环境变量覆盖） ----------
EXTERNAL_URL="${EXTERNAL_URL:-http://192.168.1.194}"
GITLAB_PACKAGE="${GITLAB_PACKAGE:-gitlab-ee}"   # gitlab-ee / gitlab-ce（TUNA 路径随包名推导）
USE_OFFICIAL_REPO="${USE_OFFICIAL_REPO:-0}"     # 1 = 改用官方源回退

GPG_KEYRING="/usr/share/keyrings/gitlab.gpg"
GPG_KEY_URL="https://packages.gitlab.com/gpg.key"
TUNA_BASE="https://mirrors.tuna.tsinghua.edu.cn"
OFFICIAL_BASE="https://packages.gitlab.com/gitlab"

# gitlab.rb 受管标记块（与 setup-backup.sh 共用同一约定）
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

# 更新 gitlab.rb 中的受管标记块（与 setup-backup.sh 同一实现，保持两份拷贝一致）：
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

# ---------- 1. 安装依赖 ----------
log_info "安装依赖包: curl openssh-server ca-certificates tzdata perl"
${SUDO} apt-get update
${SUDO} apt-get install -y curl openssh-server ca-certificates tzdata perl

# ---------- 2. GPG key（已存在则跳过；下载重试 3 次） ----------
if [[ -f "${GPG_KEYRING}" ]]; then
    log_info "GPG key 已存在，跳过下载: ${GPG_KEYRING}"
else
    log_info "下载 GitLab 官方 GPG key（最多重试 3 次）"
    tmp_key="$(mktemp)"
    ok=0
    for i in 1 2 3; do
        # 下载后校验：key 文件非空且为有效 keyring，无效视为下载失败进入重试
        if curl -fsSL "${GPG_KEY_URL}" | gpg --dearmor > "${tmp_key}" \
            && [[ -s "${tmp_key}" ]] \
            && gpg --show-keys "${tmp_key}" > /dev/null 2>&1; then
            ok=1
            break
        fi
        log_warn "第 ${i} 次下载失败，3 秒后重试"
        sleep 3
    done
    if [[ "${ok}" -ne 1 ]]; then
        rm -f "${tmp_key}"
        log_error "GPG key 下载失败。请人工下载 ${GPG_KEY_URL} 并执行 gpg --dearmor 预置到 ${GPG_KEYRING} 后重跑本脚本"
        exit 1
    fi
    ${SUDO} install -m 0644 "${tmp_key}" "${GPG_KEYRING}"
    rm -f "${tmp_key}"
    log_info "GPG key 已写入 ${GPG_KEYRING}"
fi

# ---------- 3. 配置 apt 源（TUNA 默认，官方源回退） ----------
codename="$(lsb_release -cs)"
case "${codename}" in
    jammy|noble) ;;
    *)
        log_error "仅支持 Ubuntu 22.04(jammy)/24.04(noble)，当前 codename: ${codename}"
        exit 1
        ;;
esac

if [[ "${USE_OFFICIAL_REPO}" == "1" ]]; then
    repo_url="${OFFICIAL_BASE}/${GITLAB_PACKAGE}/ubuntu"
else
    # TUNA 按包名镜像：gitlab-ee → /gitlab-ee/，gitlab-ce → /gitlab-ce/
    repo_url="${TUNA_BASE}/${GITLAB_PACKAGE}/ubuntu"
fi
list_file="/etc/apt/sources.list.d/${GITLAB_PACKAGE}.list"
list_content="deb [signed-by=${GPG_KEYRING}] ${repo_url} ${codename} main"

if [[ -f "${list_file}" ]] && grep -qxF "${list_content}" "${list_file}"; then
    log_info "apt 源已配置，跳过: ${list_file}"
else
    echo "${list_content}" | ${SUDO} tee "${list_file}" > /dev/null
    log_info "已写入 apt 源: ${list_file}"
fi
${SUDO} apt-get update

# ---------- 4. 安装 GitLab（已安装则跳过） ----------
if dpkg -s "${GITLAB_PACKAGE}" >/dev/null 2>&1; then
    log_info "${GITLAB_PACKAGE} 已安装，跳过安装步骤"
else
    log_info "开始安装 ${GITLAB_PACKAGE}（EXTERNAL_URL=${EXTERNAL_URL}），首次安装含初始化，可能耗时 5-10 分钟"
    ${SUDO} env EXTERNAL_URL="${EXTERNAL_URL}" apt-get install -y "${GITLAB_PACKAGE}"
fi

# ---------- 5. UFW：先放行 22/80，再启用（避免 SSH 断连） ----------
if ! command -v ufw >/dev/null 2>&1; then
    log_info "ufw 未安装，先行安装"
    ${SUDO} apt-get install -y ufw
fi
${SUDO} ufw allow 22/tcp
${SUDO} ufw allow 80/tcp
if ${SUDO} ufw status | grep -q "^Status: active"; then
    log_info "UFW 已处于 active 状态，跳过 enable"
else
    ${SUDO} ufw --force enable
    log_info "UFW 已启用（22/80 已放行）"
fi

# ---------- 6. 内存 <16GB：写入低内存调优标记块（官方 memory-constrained 口径） ----------
mem_kb="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
tune_kb=$((16 * 1024 * 1024))
if [[ "${mem_kb}" -lt "${tune_kb}" ]]; then
    log_info "内存 <16GB，应用低内存调优（puma worker=2、sidekiq 并发=10、关闭 prometheus 自监控）"
    block_result="$(update_managed_block /etc/gitlab/gitlab.rb \
        "puma['worker_processes'] = 2" \
        "sidekiq['max_concurrency'] = 10" \
        "prometheus_monitoring['enable'] = false")"
    if [[ "${block_result}" == "CHANGED" ]]; then
        log_info "gitlab.rb 调优配置已变更，执行 gitlab-ctl reconfigure（可能耗时 5-10 分钟）"
        ${SUDO} gitlab-ctl reconfigure
    else
        log_info "调优配置无变化，跳过 reconfigure"
    fi
else
    log_info "内存 ≥16GB，跳过低内存调优"
fi

log_info "install.sh 执行完成。首次登录请查看 /etc/gitlab/initial_root_password（24 小时后自动删除）"
