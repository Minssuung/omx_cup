#!/bin/bash
# SubagentStop: 서브에이전트 완료 알림

INPUT=$(cat)
AGENT_NAME=$(echo "$INPUT" | jq -r '.agent_name // "unknown"' 2>/dev/null)

# 데스크톱 알림
if command -v notify-send &> /dev/null; then
    notify-send "Claude Code" "서브에이전트 완료: ${AGENT_NAME}" \
        --icon=dialog-information \
        --urgency=normal \
        2>/dev/null
fi

# 소리 알림
if command -v paplay &> /dev/null; then
    paplay /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null &
elif command -v aplay &> /dev/null; then
    aplay /usr/share/sounds/sound-icons/glass-water-1.wav 2>/dev/null &
fi

echo '{"continue": true}'
