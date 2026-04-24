#!/bin/bash
# 위험한 Bash 명령 차단

# JSON 입력 읽기
INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // ""' 2>/dev/null)

# 로그 기록
mkdir -p .claude/logs
echo "[$(date '+%Y-%m-%d %H:%M:%S')] CMD: $COMMAND" >> .claude/logs/bash_commands.log

# 위험 패턴들
DANGEROUS_PATTERNS=(
    "rm -rf datasets"
    "rm -rf models"
    "rm -rf ~/.cache/huggingface"
    "rm -rf ~/\.cache/lerobot"
    "rm -rf /dev"
    "rm -rf \*"
    "rm -rf /"
    "sudo rm -rf"
    "mkfs"
    "dd if=.*of=/dev/"
    ">\s*/dev/sd"
    "chmod -R 777 /"
    "chown -R .*: /"
)

for pattern in "${DANGEROUS_PATTERNS[@]}"; do
    if echo "$COMMAND" | grep -qE "$pattern"; then
        # stderr로 메시지
        echo "⛔ 위험한 명령 차단됨: '$pattern' 패턴 감지" >&2
        echo "   실행하려던 명령: $COMMAND" >&2
        echo "   정말 실행하려면 터미널에서 직접 실행하세요" >&2
        
        # JSON으로 차단 응답
        cat << 'BLOCK'
{
  "continue": false,
  "systemMessage": "⛔ 위험한 명령이 차단되었습니다. 데이터셋/모델/시스템 파일 삭제 명령은 보안상 막혀 있습니다. 정말 필요하면 사용자가 터미널에서 직접 실행해야 합니다."
}
BLOCK
        exit 2
    fi
done

# OMX 포트에 rm, mv 등 위험한 작업
if echo "$COMMAND" | grep -qE "(rm|mv|cp)\s+.*\/dev\/tty"; then
    echo "⛔ 디바이스 파일 조작 차단됨" >&2
    cat << 'BLOCK'
{
  "continue": false,
  "systemMessage": "⛔ /dev/tty* 디바이스 파일에 대한 rm/mv/cp 명령은 차단됩니다. OMX 통신 포트가 손상될 수 있습니다."
}
BLOCK
    exit 2
fi

# 통과
echo '{"continue": true}'
