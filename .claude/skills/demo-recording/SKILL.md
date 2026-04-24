---
name: demo-recording
description: Day 3 데모 영상 촬영 가이드
trigger: 데모 영상 촬영, 발표 자료 준비, 결과 기록 시
---

# Day 3 데모 촬영 가이드

## 촬영할 장면 (우선순위 순)

### 1. 성공 데모 (필수)
- 랜덤 초기 상태 → 피라미드 완성 전 과정
- 다양한 초기 상태 2-3가지 보여주기
- 탑뷰 + 측면뷰 동시 녹화

### 2. 복구 데모 (핵심 차별점)
- 쌓는 도중 **의도적으로 무너뜨리기**
- 로봇이 **자동으로 복구**하는 장면
- partial_collapse → recover_fallen → 재시도 성공

### 3. Advantage 효과 비교 (설득력)
- **Baseline (BC)**: 같은 상황에서 실패하는 장면
- **Advantage model**: 같은 상황에서 성공하는 장면
- 나란히 비교할 수 있도록 동일 초기 상태로

### 4. Negative advantage 데모 (보너스)
- 추론 시 advantage="negative" 주입
- 로봇이 의도적으로 실패하는 모습 (재미 요소)

## 촬영 세팅

```bash
# 카메라 녹화 (탑뷰 + 측면뷰 동시)
python3 -c "
import cv2, datetime

cap_top = cv2.VideoCapture(0)
cap_side = cv2.VideoCapture(2)
cap_top.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
cap_top.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
cap_side.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
cap_side.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)

ts = datetime.datetime.now().strftime('%Y%m%d_%H%M%S')
fourcc = cv2.VideoWriter_fourcc(*'mp4v')
out_top = cv2.VideoWriter(f'demo_top_{ts}.mp4', fourcc, 30, (640, 480))
out_side = cv2.VideoWriter(f'demo_side_{ts}.mp4', fourcc, 30, (640, 480))

print('녹화 중... q 키로 종료')
while True:
    ret1, frame1 = cap_top.read()
    ret2, frame2 = cap_side.read()
    if ret1: out_top.write(frame1)
    if ret2: out_side.write(frame2)
    combined = cv2.hconcat([frame1, frame2]) if ret1 and ret2 else frame1
    cv2.imshow('Demo Recording', combined)
    if cv2.waitKey(1) & 0xFF == ord('q'):
        break

out_top.release(); out_side.release()
cap_top.release(); cap_side.release()
cv2.destroyAllWindows()
"
```

## 결과 기록 포맷

각 시나리오별 10회 시행:

```markdown
| 시나리오 | 성공/10 | 평균 시간 | 비고 |
|---------|--------|----------|------|
| 모두 세워짐 (쉬움) | /10 | s | |
| 하나 누움 (중간) | /10 | s | |
| 하나 거꾸로 (어려움) | /10 | s | |
| 혼합 (어려움) | /10 | s | |
| 붕괴 복구 | /10 | s | 복구 성공률 별도 기록 |
```

## 발표 슬라이드 구성 (제안)
1. 문제 정의 + 동기 (pi0.6 논문)
2. 시스템 구성 (하드웨어 + 소프트웨어)
3. Advantage conditioning 설명
4. 복구 학습의 핵심 아이디어
5. 데모 영상 (성공 + 복구)
6. 정량 결과 (Baseline vs Advantage)
7. 향후 계획 (OpenArm 바리스타로 확장)
