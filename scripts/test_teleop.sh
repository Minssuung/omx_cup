#!/bin/bash
# Leader-Follower teleop 연결 테스트
# 사용법: bash scripts/test_teleop.sh
#
# 테스트 순서:
#   1단계: 포트/패키지 확인 (자동)
#   2단계: Leader arm 단독 읽기 (5초)
#   3단계: Leader→Follower teleop (10초)
#
# 종료: Ctrl+C

set -euo pipefail
cd "$(dirname "$0")/.."

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

FOLLOWER_PORT="/dev/ttyACM0"
LEADER_PORT="/dev/ttyACM1"

echo "========================================"
echo "  OMX Leader-Follower Teleop 테스트"
echo "========================================"

# ── 1단계: 사전 점검 ──
echo ""
echo -e "${YELLOW}[1/3] 사전 점검${NC}"

FAIL=0

# 포트 확인
if [ -e "$FOLLOWER_PORT" ]; then
    echo -e "  ${GREEN}[OK]${NC} Follower 포트: $FOLLOWER_PORT"
else
    echo -e "  ${RED}[FAIL]${NC} Follower 포트 없음: $FOLLOWER_PORT"
    FAIL=1
fi

if [ -e "$LEADER_PORT" ]; then
    echo -e "  ${GREEN}[OK]${NC} Leader 포트: $LEADER_PORT"
else
    echo -e "  ${RED}[FAIL]${NC} Leader 포트 없음: $LEADER_PORT"
    FAIL=1
fi

# dialout 그룹
if groups | grep -q dialout; then
    echo -e "  ${GREEN}[OK]${NC} dialout 그룹 확인"
else
    echo -e "  ${RED}[FAIL]${NC} dialout 그룹에 속하지 않음 (sudo usermod -aG dialout $USER)"
    FAIL=1
fi

# venv + lerobot
if python3 -c "import lerobot" 2>/dev/null; then
    VERSION=$(python3 -c "import lerobot; print(lerobot.__version__)")
    echo -e "  ${GREEN}[OK]${NC} LeRobot $VERSION"
else
    echo -e "  ${RED}[FAIL]${NC} LeRobot import 실패 (venv 활성화 확인)"
    FAIL=1
fi

if [ "$FAIL" -ne 0 ]; then
    echo ""
    echo -e "${RED}사전 점검 실패. 위 문제를 해결 후 재시도하세요.${NC}"
    exit 1
fi

# ── 2단계: Leader arm 단독 읽기 ──
echo ""
echo -e "${YELLOW}[2/3] Leader arm 단독 읽기 (5초)${NC}"
echo "  Leader arm을 손으로 움직여보세요. 관절값이 실시간으로 표시됩니다."
echo ""

python3 << 'PYEOF'
import time
from lerobot.teleoperators.omx_leader import OmxLeader, OmxLeaderConfig

config = OmxLeaderConfig(port="/dev/ttyACM1", id="test_leader")
leader = OmxLeader(config)

print("  Leader 연결 중...")
leader.connect()
print("  연결 완료! 5초간 관절값 읽기:")
print("")

start = time.perf_counter()
try:
    while time.perf_counter() - start < 5.0:
        action = leader.get_action()
        parts = [f"{k}: {v:>7.2f}" for k, v in action.items()]
        line = " | ".join(parts)
        print(f"\r  {line}", end="", flush=True)
        time.sleep(0.05)
except KeyboardInterrupt:
    pass
finally:
    print("")
    print("")
    print("  Leader 해제 중...")
    leader.disconnect()
    print("  완료!")
PYEOF

if [ $? -ne 0 ]; then
    echo -e "${RED}Leader arm 읽기 실패${NC}"
    exit 1
fi
echo -e "  ${GREEN}[OK]${NC} Leader arm 정상"

# ── 3단계: Leader→Follower teleop ──
echo ""
echo -e "${YELLOW}[3/3] Leader→Follower Teleop (10초)${NC}"
echo "  Leader arm을 움직이면 Follower가 따라갑니다."
echo -e "  ${RED}주의: Follower가 움직입니다! 주변 정리 확인!${NC}"
echo ""
read -p "  준비되면 Enter, 건너뛰려면 s 입력: " CONFIRM

if [ "$CONFIRM" = "s" ] || [ "$CONFIRM" = "S" ]; then
    echo "  3단계 건너뜀"
else
    python3 << 'PYEOF'
import time
from lerobot.robots.omx_follower import OmxFollower, OmxFollowerConfig
from lerobot.teleoperators.omx_leader import OmxLeader, OmxLeaderConfig

leader_cfg = OmxLeaderConfig(port="/dev/ttyACM1", id="test_leader")
follower_cfg = OmxFollowerConfig(port="/dev/ttyACM0", id="test_follower")

leader = OmxLeader(leader_cfg)
follower = OmxFollower(follower_cfg)

print("  연결 중...")
leader.connect()
follower.connect()
print("  연결 완료! 10초간 teleop 실행:")
print("")

start = time.perf_counter()
loop_count = 0
try:
    while time.perf_counter() - start < 10.0:
        loop_start = time.perf_counter()
        action = leader.get_action()
        follower.send_action(action)
        loop_count += 1

        elapsed = time.perf_counter() - start
        hz = loop_count / elapsed if elapsed > 0 else 0
        parts = [f"{k}: {v:>7.2f}" for k, v in action.items()]
        line = " | ".join(parts)
        print(f"\r  [{elapsed:5.1f}s] {hz:4.0f}Hz | {line}", end="", flush=True)

        dt = time.perf_counter() - loop_start
        sleep_time = max(0, 1/60 - dt)
        if sleep_time > 0:
            time.sleep(sleep_time)
except KeyboardInterrupt:
    pass
finally:
    print("")
    print("")
    elapsed = time.perf_counter() - start
    print(f"  총 {loop_count}회 루프, 평균 {loop_count/elapsed:.0f} Hz")
    print("  해제 중...")
    follower.disconnect()
    leader.disconnect()
    print("  완료!")
PYEOF

    if [ $? -ne 0 ]; then
        echo -e "${RED}Teleop 실패${NC}"
        exit 1
    fi
    echo -e "  ${GREEN}[OK]${NC} Teleop 정상"
fi

echo ""
echo "========================================"
echo -e "  ${GREEN}Teleop 테스트 완료!${NC}"
echo "========================================"
