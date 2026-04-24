---
name: ros2-node-patterns
description: ROS2 Jazzy 노드 작성 규칙 및 패턴 가이드
trigger: ROS2 노드를 새로 만들거나 수정할 때
---

# ROS2 Jazzy 노드 작성 규칙

이 프로젝트의 ROS2 노드는 다음 규칙을 따릅니다.

## 환경 전제
- ROS2 Jazzy Jalopy, rclpy
- `source /opt/ros/jazzy/setup.bash` 후 venv 활성화 필요
- 노드 위치: `src/cup_stacking/`

## 노드 템플릿

```python
import rclpy
from rclpy.node import Node

class ExampleNode(Node):
    def __init__(self):
        super().__init__('example_node')
        
        # 파라미터 선언
        self.declare_parameter('param_name', 'default_value')
        
        # 타이머 (time.sleep 대신!)
        self.timer = self.create_timer(0.1, self.timer_callback)
        
        # 퍼블리셔/서브스크라이버
        self.publisher = self.create_publisher(MsgType, 'topic', 10)
        self.subscription = self.create_subscription(
            MsgType, 'topic', self.callback, 10)
    
    def timer_callback(self):
        self.get_logger().info('타이머 콜백')
    
    def callback(self, msg):
        self.get_logger().info(f'수신: {msg}')


def main(args=None):
    rclpy.init(args=args)
    node = ExampleNode()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()
```

## 필수 규칙

1. **로깅**: `self.get_logger().info(...)` 사용, `print()` 금지
2. **타이밍**: `time.sleep()` 금지 → `self.create_timer()` 사용
3. **콜백**: 가능한 비동기 콜백, 무거운 작업은 별도 스레드
4. **타입 힌트**: 공개 API는 타입 힌트 필수
5. **좌표계**: OMX 베이스 프레임 (x-앞, y-왼쪽, z-위, ROS REP-103)

## 이 프로젝트의 노드들

| 노드 | 파일 | 역할 |
|------|------|------|
| state_inspector | state_inspector_node.py | 카메라로 컵 상태 감지 |
| stacking_controller | stacking_controller.py | 전체 파이프라인 오케스트레이터 |
| policy_executor | policy_executor.py | IL 모델 추론 실행 |
| collapse_detector | collapse_detector.py | 붕괴 이벤트 실시간 감지 |

## LeRobot 연동
- `OmxFollower` API를 ROS2 노드 내부에서 직접 호출
- LeRobot과 rclpy가 같은 프로세스에서 동작
- 커스텀 Dynamixel 드라이버 작성하지 말 것
