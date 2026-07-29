#!/bin/bash
# auto-work.sh
# Kimi auto-work 工作流的外层编排助手。
# 负责目录初始化、环境预检、需求合并、分类落盘与日志创建。
# AI 各阶段由 Kimi 按 .kimi-code/skills/auto-work/SKILL.md 执行；本脚本不直接调用模型。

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
REQUIREMENT=""
REPO_ROOT=""

usage() {
    cat <<EOF
用法: $0 <version_id> <feature_name> [requirement]

示例:
  $0 v0.0.1 demo-feature "添加用户登录接口"
  $0 v0.0.1 demo-feature
EOF
}

init_auto_work() {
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

    REPO_ROOT="$(workflow_find_repo_root "$SCRIPT_DIR")" || workflow_die "无法定位 Git 仓库根目录"
    cd "$REPO_ROOT"

    workflow_check_required_commands

    FEATURE_DIR="Docs/Version/${VERSION_ID}/${FEATURE_NAME}"
    IDEA_FILE="${FEATURE_DIR}/idea.md"
    CLASSIFY_FILE="${FEATURE_DIR}/classification.txt"
    LOG_FILE="${FEATURE_DIR}/auto-work-log.md"

    workflow_ensure_feature_dir "$FEATURE_DIR"

    # 初始化日志
    workflow_init_log "$LOG_FILE" "auto-work log: ${VERSION_ID}/${FEATURE_NAME}"
    workflow_append_log "$LOG_FILE" "repo_root: ${REPO_ROOT}"
    workflow_append_log "$LOG_FILE" "feature_dir: ${FEATURE_DIR}"
    workflow_append_log "$LOG_FILE" "start_time: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
}

merge_and_record_requirement() {
    REQUIREMENT="$(workflow_merge_requirement "$IDEA_FILE" "$USER_REQUIREMENT")"
    if [ -z "$REQUIREMENT" ]; then
        workflow_die "未找到需求来源（idea.md 与用户参数均为空）"
    fi
    workflow_append_log "$LOG_FILE" "requirement_source: idea=$([ -f "$IDEA_FILE" ] && echo yes || echo no), args=$([ -n "$USER_REQUIREMENT" ] && echo yes || echo no)"
}

write_initial_classification() {
    # 如果已有正式产物，不覆盖分类
    if workflow_has_formal_artifacts "$FEATURE_DIR"; then
        if [ -f "$CLASSIFY_FILE" ]; then
            workflow_append_log "$LOG_FILE" "classification_exists: $(cat "$CLASSIFY_FILE" | tr '\n' ', ')"
            return 0
        fi
    fi
    # 默认写入待分类状态，由 Kimi 在后续阶段根据需求复杂度覆盖
    workflow_write_classification "$CLASSIFY_FILE" "pending" "S"
    workflow_append_log "$LOG_FILE" "classification_written: type=pending, complexity=S (待 Kimi 重新评估)"
}

main() {
    init_auto_work "$@"
    merge_and_record_requirement
    write_initial_classification

    cat <<EOF

============================================
Kimi auto-work 环境预检完成
--------------------------------------------
版本:     ${VERSION_ID}
功能:     ${FEATURE_NAME}
目录:     ${FEATURE_DIR}
日志:     ${LOG_FILE}
需求长度: $(printf '%s' "$REQUIREMENT" | wc -c) bytes
--------------------------------------------
后续请由 Kimi 按 /auto-work 工作流（.kimi-code/skills/auto-work/SKILL.md）执行各阶段：
  1. 需求分类
  2. 技术调研（如需要）
  3. 生成 feature.md
  4. Plan 迭代
  5. 任务拆分
  6. 逐任务开发
  7. 验收门禁
  8. 模块文档
  9. 推送
============================================

EOF
}

main "$@"
