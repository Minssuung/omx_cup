#!/bin/bash
# PostToolUse(Write|Edit): Python 파일 syntax 자동 검증

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // .tool_input.file // ""' 2>/dev/null)

# Python 파일이 아니면 통과
if [[ "$FILE_PATH" != *.py ]]; then
    echo '{"continue": true}'
    exit 0
fi

# 파일 존재 확인
if [ ! -f "$FILE_PATH" ]; then
    echo '{"continue": true}'
    exit 0
fi

# Python syntax 검증
ERRORS=$(python3 -m py_compile "$FILE_PATH" 2>&1)
if [ $? -ne 0 ]; then
    # 에러 메시지에서 개행을 이스케이프
    ESCAPED=$(echo "$ERRORS" | tr '\n' ' ' | sed 's/"/\\"/g')
    cat <<EOF
{
  "continue": true,
  "systemMessage": "Python syntax 오류 감지: ${ESCAPED} -- 수정이 필요합니다."
}
EOF
    exit 0
fi

# time.sleep 사용 감지 (ROS2 콜백 규칙)
if grep -n "time\.sleep" "$FILE_PATH" > /dev/null 2>&1; then
    LINES=$(grep -n "time\.sleep" "$FILE_PATH" | head -3 | tr '\n' '; ' | sed 's/"/\\"/g')
    cat <<EOF
{
  "continue": true,
  "systemMessage": "time.sleep() 사용 감지 (${LINES}). ROS2 노드에서는 타이머를 사용하세요."
}
EOF
    exit 0
fi

echo '{"continue": true}'
