---
name: omx-safety-check
description: OMX 하드웨어 안전 체크 절차
trigger: 로봇 조작, 모터 제어, 그리퍼 테스트 등 하드웨어 관련 작업 전
---

# OMX 하드웨어 안전 체크

로봇 관련 코드를 실행하기 전에 반드시 확인할 사항들입니다.

## 실행 전 체크리스트

### 1. 연결 상태
```bash
# OMX 포트 확인
ls -l /dev/ttyACM0 /dev/ttyACM1

# 포트 권한 (dialout 그룹 필요)
groups | grep dialout
```

### 2. 작업 공간 확인
- [ ] 로봇 작동 범위 내에 장애물 없음
- [ ] 종이컵 3개 배치 완료
- [ ] 미끄럼 방지 매트 고정
- [ ] USB 케이블이 로봇 동작에 걸리지 않는 위치

### 3. 소프트웨어 확인
```bash
# venv 활성화
source /home/kyle/venv/il/bin/activate

# LeRobot 버전 (ROBOTIS fork인지)
python3 -c "import lerobot; print(lerobot.__version__)"
# 0.3.4여야 함 (ROBOTIS fork)

# Dynamixel 통신 테스트
python3 -c "
from dynamixel_sdk import *
port = PortHandler('/dev/ttyACM0')
if port.openPort():
    print('Follower 포트 OK')
    port.closePort()
port2 = PortHandler('/dev/ttyACM1')
if port2.openPort():
    print('Leader 포트 OK')
    port2.closePort()
"
```

## 관절 한계 (OMX 기준)

| 관절 | 최소 (rad) | 최대 (rad) | 주의 |
|------|-----------|-----------|------|
| Joint 1 (base) | -2.82 | 2.82 | 케이블 꼬임 주의 |
| Joint 2 (shoulder) | -1.79 | 1.53 | 무거운 부하 시 주의 |
| Joint 3 (elbow) | -0.94 | 2.04 | 자기 충돌 방지 |
| Joint 4 (wrist) | -1.79 | 2.04 | |
| Gripper | 0.0 | 1.0 | 과도한 힘 주의 |

## 비상 시 대처

1. **즉시 정지**: Ctrl+C로 프로그램 종료
2. **전원 차단**: OMX 전원 스위치 OFF
3. **포트 잠김**: `sudo fuser -k /dev/ttyACM0` 로 강제 해제
4. **모터 과열**: 5분 이상 쉬기, 연속 작동 30분 이하 권장

## 코드 작성 시 안전 규칙

- 커스텀 Dynamixel 드라이버 작성 금지 (LeRobot API 사용)
- 관절값 직접 쓰기 전 소프트웨어 리밋 체크 포함
- 새 동작 실행 전 저속(50% 이하)으로 먼저 테스트
- 그리퍼 힘 제한: 종이컵이 찌그러지지 않을 정도
