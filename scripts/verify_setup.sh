#!/bin/bash
# Cup Stacking 프로젝트 - Claude Code 확장 설치 검증
PASS=0
FAIL=0
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

check() {
    local desc="$1"
    local path="$2"
    if [ -e "$path" ]; then
        echo "  [OK] $desc"
        ((PASS++))
    else
        echo "  [FAIL] $desc -- $path 없음"
        ((FAIL++))
    fi
}

check_exec() {
    local desc="$1"
    local path="$2"
    if [ -x "$path" ]; then
        echo "  [OK] $desc (실행 권한 확인)"
        ((PASS++))
    elif [ -e "$path" ]; then
        echo "  [FAIL] $desc -- 실행 권한 없음"
        ((FAIL++))
    else
        echo "  [FAIL] $desc -- $path 없음"
        ((FAIL++))
    fi
}

echo "========================================"
echo "  Cup Stacking 확장 설치 검증"
echo "========================================"

echo ""
echo "[1] CLAUDE.md"
check "CLAUDE.md" "CLAUDE.md"

echo ""
echo "[2] 훅 (settings.json + 스크립트 4개)"
check "settings.json" ".claude/settings.json"
if [ -f ".claude/settings.json" ]; then
    if jq . .claude/settings.json > /dev/null 2>&1; then
        echo "  [OK] settings.json JSON 문법 유효"
        ((PASS++))
    else
        echo "  [FAIL] settings.json JSON 문법 오류"
        ((FAIL++))
    fi

    for event in SessionStart PreToolUse PostToolUse SubagentStop; do
        if jq -e ".hooks.${event}" .claude/settings.json > /dev/null 2>&1; then
            echo "  [OK] 훅 이벤트: $event 등록됨"
            ((PASS++))
        else
            echo "  [FAIL] 훅 이벤트: $event 미등록"
            ((FAIL++))
        fi
    done
fi
check_exec "session_brief.sh" ".claude/hooks/session_brief.sh"
check_exec "block_dangerous.sh" ".claude/hooks/block_dangerous.sh"
check_exec "validate_python.sh" ".claude/hooks/validate_python.sh"
check_exec "subagent_notify.sh" ".claude/hooks/subagent_notify.sh"

echo ""
echo "[3] 서브에이전트 (3개)"
check "data-collection-helper" ".claude/agents/data-collection-helper.md"
check "advantage-act-implementer" ".claude/agents/advantage-act-implementer.md"
check "paper-research" ".claude/agents/paper-research.md"

echo ""
echo "[4] 스킬 (4개)"
check "ros2-node-patterns" ".claude/skills/ros2-node-patterns/SKILL.md"
check "lerobot-recording" ".claude/skills/lerobot-recording/SKILL.md"
check "omx-safety-check" ".claude/skills/omx-safety-check/SKILL.md"
check "demo-recording" ".claude/skills/demo-recording/SKILL.md"

echo ""
echo "[5] 프로젝트 구조"
check "src/cup_stacking/" "src/cup_stacking/__init__.py"
check "config/camera_calibration.yaml" "config/camera_calibration.yaml"
check "config/target_positions.yaml" "config/target_positions.yaml"
check "datasets/cup_stacking_v1/" "datasets/cup_stacking_v1"
check "models/baseline_act/" "models/baseline_act"
check "models/advantage_act/" "models/advantage_act"
check "scripts/" "scripts"

echo ""
echo "========================================"
echo "  결과: ${PASS} 통과 / ${FAIL} 실패"
echo "========================================"

if [ "$FAIL" -gt 0 ]; then
    exit 1
else
    echo "  모든 검증 통과!"
    exit 0
fi
