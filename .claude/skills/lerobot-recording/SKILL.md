---
name: lerobot-recording
description: LeRobot ROBOTIS fork로 데이터 수집하는 표준 절차
trigger: 에피소드 녹화, 데이터 수집, teleop 관련 작업 시
---

# LeRobot 데이터 수집 표준 절차

## 사전 조건
- LeRobot ROBOTIS fork 설치 확인 (`/home/kyle/lerobot-robotis`)
- OMX follower: `/dev/ttyACM0`, leader: `/dev/ttyACM1`
- 카메라: top=`/dev/video0`, side=`/dev/video2`
- venv 활성화: `source /home/kyle/venv/il/bin/activate`

## 기본 녹화 명령

```bash
python -m lerobot.record \
  --robot.type=omx_follower \
  --robot.port=/dev/ttyACM0 \
  --robot.id=stacking_follower \
  --robot.cameras="{
    top: {type: opencv, index_or_path: 0, width: 640, height: 480, fps: 30},
    side: {type: opencv, index_or_path: 2, width: 640, height: 480, fps: 30}
  }" \
  --teleop.type=omx_leader \
  --teleop.port=/dev/ttyACM1 \
  --teleop.id=stacking_leader \
  --dataset.repo_id=kyle/cup_stacking_v1 \
  --dataset.num_episodes=<개수> \
  --dataset.episode_time_s=20 \
  --dataset.single_task="<서브태스크명>"
```

## 서브태스크별 수집 목표

| 서브태스크 | 목표 | 시간/에피소드 | 비고 |
|-----------|------|-------------|------|
| flip_up | 15 | ~10초 | 누운 컵 세우기 |
| flip_over | 15 | ~12초 | 거꾸로 된 컵 뒤집기 |
| place_base_left | 12 | ~8초 | 바닥 왼쪽 배치 |
| place_base_right | 12 | ~8초 | 바닥 오른쪽 배치 |
| place_top | 15 | ~10초 | 맨 위 올리기 (가장 어려움) |
| recover_fallen | 15 | ~12초 | 떨어진 컵 회수 |
| realign_base | 10 | ~8초 | 바닥 재정렬 |
| reset_workspace | 8 | ~15초 | 전체 초기화 |

## 수집 시 주의사항

1. **positive/negative 비율**: 각 태스크에서 약 65:35
2. **실패도 저장**: negative 에피소드도 학습에 필수 (advantage conditioning)
3. **복구 시연**: 자연 실패 부족 시 일부러 무너뜨린 후 녹화
4. **한 에피소드 = 한 동작**: 복합 동작을 하나에 넣지 말 것
5. **라벨링 즉시**: 수집 직후 advantage 라벨 + weight 기록

## 수집 후 체크

```bash
# 에피소드 수 확인
ls datasets/cup_stacking_v1/data/*.parquet | wc -l

# 메타데이터 확인
python3 -c "
import json
with open('datasets/cup_stacking_v1/episode_metadata.json') as f:
    meta = json.load(f)
print(f'총 에피소드: {len(meta)}')
for ep_id, info in list(meta.items())[:5]:
    print(f'  {ep_id}: {info}')
"
```
