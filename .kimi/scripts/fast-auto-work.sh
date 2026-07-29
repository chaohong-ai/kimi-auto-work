#!/bin/bash
# fast-auto-work.sh
# Kimi fast-auto-work 的外层编排助手。
# 负责环境预检、干净工作区检查、需求合并、fast 分类落盘与日志创建。

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=./workflow-helpers.sh
source "${SCRIPT_DIR}/workflow-helpers.sh"

VERSION_ID=""
FEATURE_NAME=""
USER_REQUIREMENT=""
FEATURE_DIR=""
IDEA_FILE=""
CLASSIFY_FILE=""
LOG_FILE=""
ESCALATION_FILE=""
ARTIFACT_DIR=""
REQUIREMENT=""
REPO_ROOT=""
FORCE_COMMIT=0
GATE_TIMEOUT=900

usage() {
    cat <<EOF
用法: $0 <version_id> <feature_name> [requirement]

环境变量:
  FAST_AUTO_WORK_COMMIT=1      门禁通过后自动创建本地 commit
  FAST_AUTO_WORK_GATE_TIMEOUT  单条构建/测试命令超时（秒），默认 900

示例:
  FAST_AUTO_WORK_COMMIT=1 $0 v0.0.1 demo-fix "修复空指针"
EOF
}

init_fast_auto_work() {
    VERSION_ID="${1:-}"
    FEATURE_NAME="${2:-}"
    USER_REQUIREMENT="${3:-}"

    if [ -z "$VERSION_ID" ] || [ -z "$FEATURE_NAME" ]; then
        usage >&2
        exit 64
    fi

    if ! workflow_validate_slug "$VERSION_ID"; then
        workflow_die "version_id 包含不安全字符: $VERSION_ID"
    fi
    if ! workflow_validate_slug "$FEATURE_NAME"; then
        workflow_die "feature_name 包含不安全字符: $FEATURE_NAME"
    fi

    FORCE_COMMIT="${FAST_AUTO_WORK_COMMIT:-0}"
    GATE_TIMEOUT="${FAST_AUTO_WORK_GATE_TIMEOUT:-900}"
    if ! workflow_validate_positive_int "$GATE_TIMEOUT"; then
        workflow_die "FAST_AUTO_WORK_GATE_TIMEOUT 必须是正整数"
    fi

    REPO_ROOT="$(workflow_find_repo_root "$SCRIPT_DIR")" || workflow_die "无法定位 Git 仓库根目录"
    cd "$REPO_ROOT"

    workflow_check_required_commands

    FEATURE_DIR="Docs/Version/${VERSION_ID}/${FEATURE_NAME}"
    IDEA_FILE="${FEATURE_DIR}/idea.md"
    CLASSIFY_FILE="${FEATURE_DIR}/classification.txt"
    LOG_FILE="${FEATURE_DIR}/fast-auto-work-log.md"
    ESCALATION_FILE="${FEATURE_DIR}/fast-auto-work-escalation.md"
    ARTIFACT_DIR="${FEATURE_DIR}/fast-auto-work-artifacts"

    workflow_ensure_feature_dir "$FEATURE_DIR"
    mkdir -p "$ARTIFACT_DIR"

    workflow_init_log "$LOG_FILE" "fast-auto-work log: ${VERSION_ID}/${FEATURE_NAME}"
    workflow_append_log "$LOG_FILE" "repo_root: ${REPO_ROOT}"
    workflow_append_log "$LOG_FILE" "feature_dir: ${FEATURE_DIR}"
    workflow_append_log "$LOG_FILE" "start_time: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    workflow_append_log "$LOG_FILE" "gate_timeout: ${GATE_TIMEOUT}s"
}

check_clean_workspace() {
    if workflow_has_formal_artifacts "$FEATURE_DIR"; then
        workflow_die "feature 目录已存在正式 auto-work 产物，不能进入 fast track。请改用 /auto-work 或 /manual-work"
    fi

    if ! workflow_is_workspace_clean; then
        workflow_die "工作区不干净。fast-auto-work 要求启动前工作区干净。请先 commit 或 stash 现有改动。"
    fi
    workflow_append_log "$LOG_FILE" "workspace_check: clean"
}

merge_and_record_requirement() {
    REQUIREMENT="$(workflow_merge_requirement "$IDEA_FILE" "$USER_REQUIREMENT")"
    if [ -z "$REQUIREMENT" ]; then
        workflow_die "未找到需求来源（idea.md 与用户参数均为空）"
    fi
    workflow_append_log "$LOG_FILE" "requirement_source: idea=$([ -f "$IDEA_FILE" ] && echo yes || echo no), args=$([ -n "$USER_REQUIREMENT" ] && echo yes || echo no)"
}

write_fast_classification() {
    # 如果已有分类且不是 fast 运行时标记，报错
    if [ -f "$CLASSIFY_FILE" ]; then
        if ! grep -q '^type=direct$' "$CLASSIFY_FILE" 2>/dev/null ||
           ! grep -q '^complexity=S$' "$CLASSIFY_FILE" 2>/dev/null ||
           ! grep -q '^forced_by=fast-auto-work$' "$CLASSIFY_FILE" 2>/dev/null; then
            workflow_die "已有非 fast-auto-work 分类文件，拒绝覆盖: $CLASSIFY_FILE"
        fi
    fi
    workflow_write_classification "$CLASSIFY_FILE" "direct" "S" "fast-auto-work" "M"
    workflow_append_log "$LOG_FILE" "classification_written: type=direct, complexity=S, forced_by=fast-auto-work, minimum_complexity=M"
}

write_escalation() {
    local reason="$1"
    mkdir -p "$(dirname "$ESCALATION_FILE")"
    cat > "$ESCALATION_FILE" <<EOF
# Fast Auto Work Escalation

- feature: ${FEATURE_NAME}
- version: ${VERSION_ID}
- reason: ${reason}
- log: ${LOG_FILE}
- requirement_handoff: ${IDEA_FILE}
- minimum_complexity: M
- next: /auto-work ${VERSION_ID} ${FEATURE_NAME}
- alternative: /manual-work ${VERSION_ID} ${FEATURE_NAME}
EOF
    workflow_append_log "$LOG_FILE" "escalation_written: ${reason}"
}

main() {
    init_fast_auto_work "$@"
    check_clean_workspace
    merge_and_record_requirement
    write_fast_classification

    cat <<EOF

============================================
Kimi fast-auto-work 环境预检完成
--------------------------------------------
版本:       ${VERSION_ID}
功能:       ${FEATURE_NAME}
目录:       ${FEATURE_DIR}
日志:       ${LOG_FILE}
产物目录:   ${ARTIFACT_DIR}
自动 commit: $([ "$FORCE_COMMIT" = "1" ] && echo yes || echo no)
需求长度:   $(printf '%s' "$REQUIREMENT" | wc -c) bytes
--------------------------------------------
后续请由 Kimi 按 /fast-auto-work 工作流（.kimi-code/skills/fast-auto-work/SKILL.md）执行：
  1. 直接实现代码（≤3 实现文件）
  2. 运行编译/测试门禁
  3. 如超出快路径范围，写入 escalation 文件并停止
  4. 如通过且 FAST_AUTO_WORK_COMMIT=1，由外层创建本地 commit
============================================

EOF
}

main "$@"
