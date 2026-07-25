#!/bin/bash
# workflow-helpers.sh
# Kimi auto-work 编排脚本的共享辅助函数。
# 本脚本只提供安全的文件/目录/校验能力，不执行任何模型调用。

set -euo pipefail

# 验证 slug 是否安全可用作目录/文件名
workflow_validate_slug() {
    local value="$1"
    local device_base device_base_upper

    if [ "${#value}" -lt 1 ] || [ "${#value}" -gt 128 ] ||
       [[ ! "$value" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || [[ "$value" == *. ]]; then
        return 1
    fi
    device_base="${value%%.*}"
    device_base_upper="${device_base^^}"
    case "$device_base_upper" in
        CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9]) return 1 ;;
    esac
    return 0
}

# 验证非负整数
workflow_validate_uint() {
    [[ "${1:-}" =~ ^[0-9]+$ ]] && [ "${#1}" -le 10 ]
}

# 验证正整数
workflow_validate_positive_int() {
    workflow_validate_uint "${1:-}" && [ "$1" != "0" ]
}

# 打印错误并退出
workflow_die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

# 定位仓库根目录
workflow_find_repo_root() {
    local script_dir="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
    git -C "$script_dir" rev-parse --show-toplevel 2>/dev/null
}

# 确保 feature 目录结构存在
workflow_ensure_feature_dir() {
    local feature_dir="$1"
    local version_dir
    version_dir="$(dirname "$feature_dir")"
    if [ -L "$feature_dir" ] || [ -L "$version_dir" ]; then
        workflow_die "feature 路径或版本路径不得为 symlink"
    fi
    mkdir -p "$feature_dir" || workflow_die "无法创建 feature 目录: $feature_dir"
}

# 检查必要命令是否存在
workflow_check_required_commands() {
    local cmd
    for cmd in git bash find mktemp mkdir dirname readlink realpath; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            workflow_die "缺少必需命令: $cmd"
        fi
    done
}

# 安全写入文件：先写临时文件再原子重命名
workflow_safe_write() {
    local target="$1"
    local content="$2"
    local tmp
    tmp="$(mktemp "${target}.tmp.XXXXXX")" || workflow_die "无法创建临时文件"
    printf '%s' "$content" > "$tmp" || {
        rm -f -- "$tmp"
        workflow_die "无法写入临时文件"
    }
    mv -- "$tmp" "$target" || workflow_die "无法写入目标文件: $target"
}

# 检查工作区是否干净（仅 tracked 文件）
workflow_is_workspace_clean() {
    git diff --quiet 2>/dev/null && git diff --cached --quiet 2>/dev/null
}

# 收集工作区变更文件（含 untracked），输出 NUL 分隔到 stdout
workflow_collect_changed_files() {
    {
        git -c core.quotepath=false diff --no-renames --name-only -z
        git -c core.quotepath=false ls-files --others --exclude-standard -z
    } | sort -zu
}

# 检查 feature 目录下是否已有正式 auto-work 产物（非 fast runtime）
workflow_has_formal_artifacts() {
    local feature_dir="$1"
    local file
    for file in "$feature_dir/feature.md" "$feature_dir/plan.md" "$feature_dir/tasks/README.md"; do
        [ -e "$file" ] && return 0
    done
    return 1
}

# 写入 classification.txt
workflow_write_classification() {
    local file="$1"
    local type="$2"
    local complexity="$3"
    local forced_by="${4:-}"
    local minimum_complexity="${5:-}"
    local tmp
    tmp="$(mktemp "${file}.tmp.XXXXXX")" || workflow_die "无法创建临时文件"
    (
        echo "type=${type}"
        echo "complexity=${complexity}"
        if [ -n "$forced_by" ]; then
            echo "forced_by=${forced_by}"
        fi
        if [ -n "$minimum_complexity" ]; then
            echo "minimum_complexity=${minimum_complexity}"
        fi
    ) > "$tmp" || {
        rm -f -- "$tmp"
        workflow_die "无法写入临时文件"
    }
    mv -- "$tmp" "$file" || workflow_die "无法写入目标文件: $file"
}

# 读取 idea.md 并与用户补充需求合并
workflow_merge_requirement() {
    local idea_file="$1"
    local user_requirement="$2"
    local merged=""

    if [ -f "$idea_file" ]; then
        merged="$(cat "$idea_file")"
    fi

    if [ -n "$user_requirement" ]; then
        if [ -n "$merged" ]; then
            merged+="\n\n---\n补充需求：\n${user_requirement}"
        else
            merged="$user_requirement"
        fi
    fi

    printf '%s' "$merged"
}

# 追加日志
workflow_append_log() {
    local log_file="$1"
    local message="$2"
    printf '%s\n' "$message" >> "$log_file"
}

# 创建空日志文件
workflow_init_log() {
    local log_file="$1"
    local title="$2"
    mkdir -p "$(dirname "$log_file")"
    printf '# %s\n\n' "$title" > "$log_file"
}
