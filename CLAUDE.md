# 3컵 피라미드 쌓기 로봇 프로젝트 (2-1 구조 + 복구)

## 프로젝트 개요

혼자 진행하는 3일짜리 포트폴리오 프로젝트. OMX 로봇팔에게
3컵 피라미드(바닥 2개 + 위 1개) 쌓기를 가르친다.

**핵심 차별점**:
1. 컵이 **세워진/누운/거꾸로** 랜덤 초기 상태에서 시작
2. 쌓다가 **무너지면 자동 복구**하여 재시도

**기술적 핵심**: Physical Intelligence의 pi0.6 논문(2025)에서 제안한
**advantage conditioning** 기법을 저사양 로봇 + 제한된 데이터 조건에서 재현.
특히 실패→복구 경험 학습이 핵심 기여.

**큰 그림과의 연결**: 향후 OpenArm 드립커피 바리스타 로봇의 축소판 PoC.
같은 학습 기법, 더 단순한 태스크.

## 하드웨어

- **Follower**: OpenManipulator-X (OMX), 4-DOF + 그리퍼
  - 포트: `/dev/ttyACM0`
  - 그리퍼: 평행 2핑거, 실리콘 패드 부착 완료
- **Leader**: OMX leader arm (텔레오퍼레이션용)
  - 포트: `/dev/ttyACM1`
- **카메라**: USB 웹캠 2대 (탑뷰 + 측면뷰), 640x480 @ 30fps
  - 탑뷰: `/dev/video0` (USB 2.0 Camera)
  - 측면뷰: `/dev/video2` (Innomaker-U20CAM-720P)
- **소품**: 종이컵 3개(동일), 미끄럼 방지 매트, 마스킹 테이프

## 소프트웨어 스택

- **OS**: Ubuntu 24.04
- **ROS2**: Jazzy Jalopy
- **LeRobot**: **ROBOTIS fork** (HuggingFace 원본 아님!)
  - 설치: https://ai.robotis.com/omx/setup_guide_lerobot.html
- **Python**: 3.12 (venv: `/home/kyle/venv/il`)
- **주요 라이브러리**: OpenCV 4.x, rclpy
- **GPU**: RTX 3060 Laptop (6GB VRAM)
- **LeRobot 경로**: `/home/kyle/lerobot-robotis` (editable install)
- **ROS2 사용 시**: `source /opt/ros/jazzy/setup.bash` 먼저 실행 필요

## 태스크 정의

### 목표 상태
2-1 피라미드: 바닥에 컵 2개 나란히, 그 사이 홈에 1개.

### 초기 상태 (랜덤화)
각 컵이 3가지 상태 중 하나:
- `standing` - 입구가 위로 (쉬움)
- `lying` - 옆으로 누움 (중간)
- `upside_down` - 입구가 아래로 (어려움)

### 붕괴 상태
쌓는 도중 발생할 수 있는 상태:
- `partial_collapse` - 일부만 무너짐 (예: 맨 위 컵만 떨어짐)
- `full_collapse` - 전체 무너짐
- `displaced` - 제자리 이탈 (흔들려서 옆으로 밀림)

### 서브태스크 (Language-Conditioned IL)

#### 기본 스태킹 태스크
| ID | 이름 | 언어 프롬프트 | 시연 수 |
|----|------|-------------|--------|
| 1 | `flip_up` | "누워있는 컵 세우기" | 15 |
| 2 | `flip_over` | "거꾸로 된 컵 뒤집기" | 15 |
| 3 | `place_base_left` | "바닥 왼쪽에 컵 놓기" | 12 |
| 4 | `place_base_right` | "바닥 오른쪽에 컵 놓기" | 12 |
| 5 | `place_top` | "맨 위에 컵 올리기" | 15 |

#### 복구 태스크
| ID | 이름 | 언어 프롬프트 | 시연 수 |
|----|------|-------------|--------|
| 6 | `recover_fallen` | "떨어진 컵 회수하기" | 15 |
| 7 | `realign_base` | "바닥 컵 정렬 재조정" | 10 |
| 8 | `reset_workspace` | "작업 공간 초기화" | 8 |

**시연 합계: 102개**

각 서브태스크에서 positive/negative 비율 대략 65:35.

## 프로젝트 구조

```
cup_stacking/
├── CLAUDE.md                    # 이 파일
├── README.md
├── src/
│   └── cup_stacking/            # ROS2 패키지
│       ├── state_inspector_node.py   # 컵 상태 + 붕괴 감지
│       ├── stacking_controller.py    # 전체 파이프라인 (복구 로직 포함)
│       ├── policy_executor.py        # IL 모델 실행
│       └── collapse_detector.py      # 붕괴 이벤트 감지
├── config/
│   ├── camera_calibration.yaml
│   └── target_positions.yaml    # 피라미드 목표 좌표
├── datasets/
│   └── cup_stacking_v1/         # LeRobot 데이터셋
├── models/
│   ├── baseline_act/            # BC 베이스라인
│   └── advantage_act/           # Advantage conditioning 모델
└── scripts/
    ├── collect_demos.sh
    ├── train_baseline.sh
    ├── train_advantage.sh
    └── run_full_pipeline.sh
```

## 복구 로직 상세

### 붕괴 감지 방법
매 서브태스크 완료 후 비전으로 체크:
1. 컵 개수 확인 (3개 모두 보이는지)
2. 각 컵 위치 확인 (작업 영역 내인지)
3. 쌓인 층수 확인 (예상 층수와 일치하는지)
4. 컵 자세 재확인 (다시 누워있지 않은지)

### 복구 정책 트리
```
붕괴 감지 시:
├─ partial_collapse (맨 위만 떨어짐)
│   └─ recover_fallen → place_top 재시도
│
├─ full_collapse (전체 무너짐)
│   ├─ reset_workspace (모든 컵 회수)
│   └─ 처음부터 재시작 (초기 상태 다시 INSPECT)
│
├─ displaced (살짝 틀어짐)
│   └─ realign_base (바닥 재정렬)
│
└─ stuck (3회 연속 실패)
    └─ reset_workspace + 다음 라운드로
```

### 복구 시 Advantage 규칙 (중요)
복구 에피소드는 **학습 데이터로 매우 가치 높음** (논문 핵심 주장):
- 성공적 복구 → `positive`, weight=**2.5** (일반 성공보다 높게!)
- 복구 실패 → `negative`, weight=**1.5**

이유: pi0.6 논문 기준 "인간 개입/복구 데이터는 일반 시연보다 유용"

## 코딩 규칙

### 스타일
- Python 3.12, 공개 API는 타입 힌트 필수
- ROS2 노드: `rclpy` 사용, 가능한 비동기 콜백
- 로깅: 노드에선 `self.get_logger().info(...)`, CLI 외 `print` 금지

### 네이밍
- 컵 ID: `0`, `1`, `2` (카메라에서 보이는 순서)
- 컵 상태: 영어 유지 (`standing`, `lying`, `upside_down`)
- 붕괴 상태: 영어 유지 (`partial_collapse`, `full_collapse`, `displaced`)
- 서브태스크명: 영어 snake_case

### 좌표계
- 카메라 프레임: 이미지 좌표 (px), 원점 좌상단
- 로봇 프레임: OMX 베이스, x-앞, y-왼쪽, z-위 (ROS REP-103)
- `target_positions.yaml`에 피라미드 목표 좌표 저장

## 중요한 Do / Don't

### DO
- LeRobot의 `OmxFollower` API를 ROS2 노드 내부에서 직접 호출
- **Leader-follower teleop으로 시연 수집** (OMX leader arm 사용)
- **성공 + 실패 + 복구 에피소드 모두 수집** - 버리지 말 것
- 각 에피소드 수집 후 advantage 라벨 + weight 바로 기록
- 그리퍼 테스트 먼저 (Day 0) - 3가지 컵 자세 모두 잡을 수 있는지
- **복구 시연은 일부러 무너뜨린 후 수집** (자연 실패만 기다리면 부족)

### DON'T
- 원본 `lerobot` pip 설치 금지 - 반드시 ROBOTIS fork
- 커스텀 Dynamixel 드라이버 작성 금지
- 컵 위치 하드코딩 금지 - 매번 비전으로 파악
- ROS2 콜백에서 `time.sleep()` 금지 - 타이머 사용
- 복구 태스크를 별도 모델로 분리 금지 - 같은 모델이 language로 구분

## 전체 파이프라인

```python
def run_full_pipeline():
    # 1. INSPECT - 초기 상태 파악
    cup_states = inspect_cups()

    # 2. ORIENT - 비정상 컵 교정
    for cup_id, state in cup_states.items():
        if state == "lying":
            execute_with_recovery("flip_up", cup_id)
        elif state == "upside_down":
            execute_with_recovery("flip_over", cup_id)

    # 3. STACK - 피라미드 쌓기
    execute_with_recovery("place_base_left", cup_id=0)
    execute_with_recovery("place_base_right", cup_id=1)
    execute_with_recovery("place_top", cup_id=2)

    # 4. 최종 검증
    return check_pyramid_complete()


def execute_with_recovery(subtask, cup_id, max_retries=3):
    """핵심: 복구 로직이 포함된 실행 함수"""
    for attempt in range(max_retries):
        # IL 정책 실행 (항상 positive advantage)
        policy.execute(subtask, cup_id, advantage="positive")

        # 붕괴 감지
        collapse_type = detect_collapse()

        if collapse_type is None:
            return True  # 성공

        # 복구 시도
        if collapse_type == "partial_collapse":
            policy.execute("recover_fallen", advantage="positive")
        elif collapse_type == "displaced":
            policy.execute("realign_base", advantage="positive")
        elif collapse_type == "full_collapse":
            policy.execute("reset_workspace", advantage="positive")
            return False  # 처음부터 재시작 필요

    return False  # 3회 실패 - 포기
```

## 성공 기준

### Baseline (BC, advantage 없음)
- 정돈된 초기 상태 + 무붕괴: 80%+
- 랜덤 초기 상태: 40%+ (붕괴 시 복구 불가)

### Advantage conditioning (목표)
- 랜덤 초기 상태 + 복구 가능: 70%+
- 복구 시나리오에서 복구 성공률: 60%+
- 전체 파이프라인 (복구 포함): 평균 120초 이내

### 초기 상태 분포 (평가용)
| 상태 | 패턴 | 비율 |
|------|------|-----|
| 모두 세워짐 | 쉬움 | 25% |
| 하나 누움 | 중간 | 25% |
| 하나 거꾸로 | 어려움 | 15% |
| 혼합 | 어려움 | 15% |
| **쌓는 중 붕괴 유도** | **복구 테스트** | **20%** |

## Advantage 라벨 규칙

### 일반 성공
- 부드럽게 성공 → `positive`, weight=1.5
- 간신히 성공 → `positive`, weight=1.0

### 복구 관련 (가중치 높음)
- **성공적 복구** → `positive`, weight=**2.5**
- 복구 시도 중 부분 성공 → `positive`, weight=1.5
- 복구 실패 → `negative`, weight=1.5

### 일반 실패
- 옆 컵 건드림 → `negative`, weight=1.5
- 컵 떨어뜨림 → `negative`, weight=2.0
- 피라미드 붕괴 (복구 없이) → `negative`, weight=3.0
- 엉뚱한 위치 → `negative`, weight=2.5

### 치명적 실패
- 컵을 작업영역 밖으로 떨어뜨림 → `negative`, weight=3.5
- 로봇이 컵이 아닌 것을 잡음 → `negative`, weight=4.0

## 데이터 수집 방법 (Leader-Follower)

```bash
# Teleop으로 시연 수집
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
  --dataset.repo_id=yourname/cup_stacking_v1 \
  --dataset.num_episodes=15 \
  --dataset.episode_time_s=20 \
  --dataset.single_task="place_base_left"
```

### 복구 시연 수집 팁
1. 정상 시연 중 **자연스럽게 실패하는 경우** 그대로 복구 시연 이어서
2. 자연 실패 부족하면 **인위적으로 무너뜨린 후** 복구 시연
   - 바닥 컵 살짝 밀어 `displaced` 상황 만들기
   - 맨 위 컵 집게로 살짝 쳐서 떨어뜨리기
3. 복구 시연은 **한 에피소드 = 한 복구**로 분리 녹화

## 참고 자료

- pi0.6 논문: arXiv:2511.14759
- LeRobot OMX 문서: https://ai.robotis.com/omx/setup_guide_lerobot.html
- ROS2 Jazzy: https://docs.ros.org/en/jazzy/
- OMX 매뉴얼: https://emanual.robotis.com/docs/en/platform/openmanipulator_x/
- RECAP 블로그: https://www.pi.website/blog/pistar06

## Claude Code에 도움 요청할 때

- 작은 단위로 요청 (한 번에 노드 하나)
- 편집 중인 파일 명시
- 디버깅 시 실제 에러 메시지 그대로 붙여넣기
- ROS2 관련 이슈는 `source install/setup.bash` 실행했는지 먼저 확인

## 진행 로그

### Day 0 (날짜: ____)
- [ ] 환경 세팅 완료 (LeRobot ROBOTIS fork 설치 확인)
- [ ] Leader-follower teleop 작동 확인
- [ ] 그리퍼 테스트 - 3가지 컵 자세 (세움/누움/거꾸로)
- [ ] 카메라 캘리브레이션 (탑뷰 + 측면뷰)
- [ ] 작업 공간 세팅 (마스킹 테이프로 영역 표시)
- [ ] CLAUDE.md 읽고 팀원 공유 (혼자지만 본인이 읽기)

### Day 1 (날짜: ____)
**기본 스태킹 시연 (오전):**
- [ ] `flip_up` 15개 (positive 10, negative 5)
- [ ] `flip_over` 15개
- [ ] `place_base_left` 12개
- [ ] `place_base_right` 12개
- [ ] `place_top` 15개

**복구 시연 (오후):**
- [ ] `recover_fallen` 15개 (인위적 붕괴 포함)
- [ ] `realign_base` 10개
- [ ] `reset_workspace` 8개

**저녁:**
- [ ] advantage 라벨링 (각 에피소드에 + weight)
- [ ] 데이터 품질 체크, 불량 에피소드 삭제

### Day 2 (날짜: ____)
- [ ] Baseline (BC) 학습 시작
- [ ] Baseline 평가 (무붕괴 시나리오)
- [ ] Advantage conditioning 모델 구현
- [ ] Advantage 모델 학습
- [ ] Advantage 모델 평가 (붕괴 시나리오 포함)

### Day 3 (날짜: ____)
- [ ] 전체 파이프라인 통합 (복구 로직 포함)
- [ ] 5가지 시나리오 평가
- [ ] 데모 영상 촬영 (성공 + 복구 장면 + negative 모드)
- [ ] 발표 자료 작성
- [ ] 메인 프로젝트로의 확장 방안 정리
