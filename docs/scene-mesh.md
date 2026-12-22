# 실제 방을 기준으로 편집하기

Quest 3의 시스템 공간 스캔과 공간 데이터 권한을 이용하면 실제 책상 위에 가상 큐브를 놓고 벽과의 충돌을 처리할 수 있다. 현재 샘플은 방 스캔 요청, 사물 분류 표시와 로컬 핀을 지원한다. 방 메시를 Mac으로 전송하거나 에디터에 표시하는 기능은 아직 없다.

## 별도 확장으로 구현할 경우

1. 헤드셋에서 OpenXRFbSceneManager로 공간을 조회한다. 책상 상판처럼 단순한 곳은 분류와 평면 경계를 사용한다. 불규칙한 공간은 GLOBAL_MESH 엔티티에서 삼각형 메시를 얻고 정적 충돌체를 만든다.
2. 사용자가 가져오기를 선택하면 필요한 평면이나 단순화한 메시만 USB로 보낸다. Mac에서는 별도 읽기 전용 노드로 표시하고 프로젝트 저장은 명시적으로 선택하게 한다.
3. 기준 앵커에 대한 상대 좌표로 소품을 배치한다. 헤드셋에서 앵커를 다시 찾은 후 배치를 복원한다. 추적을 잃으면 전송을 멈추고 정렬을 다시 확인한다.
4. 책상 위치를 옮기면 스캔을 갱신한다. 실시간 가림은 Environment Depth로 처리한다. 스캔 메시의 충돌체는 움직이는 물체를 자동으로 따라가지 않는다.

[Godot OpenXR Vendors의 Meta Scene Manager 안내](https://godotvr.github.io/godot_openxr_vendors/manual/meta/scene_manager.html) · [Environment Depth](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html)
