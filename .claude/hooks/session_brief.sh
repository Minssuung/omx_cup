#!/bin/bash
# 세션 시작 시 프로젝트 현황 브리핑

echo "════════════════════════════════════════"
echo "🤖 Cup Stacking 프로젝트 현황"
echo "════════════════════════════════════════"

# Git 상태
echo ""
echo "📝 Git 상태:"
git status --short 2>/dev/null | head -10 || echo "  (git repo 아님)"

# 에피소드 현황
echo ""
echo "🎬 수집된 에피소드:"
if [ -d "datasets/cup_stacking_v1/data" ]; then
    COUNT=$(find datasets/cup_stacking_v1/data -name "*.parquet" 2>/dev/null | wc -l)
    echo "  총 $COUNT 개 (목표: 102개)"
    echo "  최근 5개:"
    ls -t datasets/cup_stacking_v1/data/*.parquet 2>/dev/null | head -5 | sed 's/^/    /'
else
    echo "  아직 수집 전 (0/102)"
fi

# 서브태스크별 집계
echo ""
echo "📊 서브태스크별 수집 현황:"
if [ -f "datasets/cup_stacking_v1/episode_metadata.json" ]; then
    python3 -c "
import json
try:
    with open('datasets/cup_stacking_v1/episode_metadata.json') as f:
        meta = json.load(f)
    from collections import Counter
    tasks = Counter(ep.get('subtask', 'unknown') for ep in meta.values())
    targets = {
        'flip_up': 15, 'flip_over': 15,
        'place_base_left': 12, 'place_base_right': 12,
        'place_top': 15, 'recover_fallen': 15,
        'realign_base': 10, 'reset_workspace': 8
    }
    for task, target in targets.items():
        count = tasks.get(task, 0)
        bar = '█' * min(count, target) + '░' * max(0, target - count)
        print(f'  {task:20s} [{bar}] {count}/{target}')
except Exception as e:
    print(f'  메타데이터 읽기 실패: {e}')
" 2>/dev/null
else
    echo "  메타데이터 없음"
fi

# 모델 체크포인트
echo ""
echo "🧠 학습된 모델:"
if [ -d "models" ]; then
    ls models/ 2>/dev/null | sed 's/^/  /' || echo "  없음"
else
    echo "  없음"
fi

# OMX 연결 상태
echo ""
echo "🔌 하드웨어:"
if ls /dev/ttyACM* 2>/dev/null | head -2 > /tmp/omx_ports; then
    while read port; do
        echo "  ✅ $port 연결됨"
    done < /tmp/omx_ports
else
    echo "  ⚠️  OMX 미연결 (/dev/ttyACM* 없음)"
fi

# 웹캠
if ls /dev/video* 2>/dev/null | head -2 | grep -q video; then
    CAM_COUNT=$(ls /dev/video* 2>/dev/null | wc -l)
    echo "  ✅ 카메라 $CAM_COUNT 개 감지"
else
    echo "  ⚠️  카메라 미감지"
fi

# 미완료 TODO (CLAUDE.md에서)
echo ""
echo "📋 미완료 작업 (CLAUDE.md):"
if [ -f "CLAUDE.md" ]; then
    grep "\- \[ \]" CLAUDE.md 2>/dev/null | head -5 | sed 's/^/  /'
fi

# ROS2 환경 체크
echo ""
echo "🌐 ROS2 환경:"
if [ -n "$ROS_DISTRO" ]; then
    echo "  ✅ $ROS_DISTRO 활성화"
else
    echo "  ⚠️  source /opt/ros/jazzy/setup.bash 필요"
fi

echo ""
echo "════════════════════════════════════════"
echo ""
