# Quest Live Spatial · 0.3.0

Godot 4.8에서 스캔한 방을 현재 3D 씬에 겹쳐 보고, 헤드셋으로 가상 물체를 배치하는 선택형 플러그인이다. 이 개발 버전은 Quest Live 1.0 배포본에 포함되지 않는다.

## 설치 조합

| 작업 | 설치할 플러그인 |
| --- | --- |
| 기존 USB 핫 리로드 | Quest Live |
| 저장한 `.qlroom`을 열어 3D 편집에 참고 | Quest Live Spatial |
| Quest에서 스캔 가져오기, 헤드셋에서 배치 | 둘 다 활성화하고 Quest Live 1.1 개발 버전으로 만든 디버그 앱 사용 |

저장소의 `tools/package-addon.sh`는 두 ZIP을 따로 만든다. 필요한 ZIP을 프로젝트 루트에 풀고 프로젝트 설정 → 플러그인에서 켠다. 이 저장소의 샘플은 둘 다 켜져 있다. 기존 에디터가 열려 있었다면 작업을 저장한 뒤 프로젝트를 다시 연다. 코어와 함께 쓰면 Spatial이 기존 6088 연결을 공유한다. Spatial만 사용할 때는 ADB, Quest, Meta SDK가 필요 없다.

## 방을 기준으로 배치하기

1. 샘플의 `sample/main.tscn`을 열고 새 디버그 APK를 한 번 설치한다. Quest에서 공간 데이터 권한을 허용한다. 필요하면 왼쪽 스틱을 눌러 방 스캔을 완료한다.
2. **Spatial → Quest에서 가져오기**를 누른다. 추적 중인 GLOBAL_MESH의 삼각형을 현재 씬 루트 기준으로 가져온다. 명암이 있는 불투명 표면으로 표시되며 미리보기는 씬에 저장되지 않는다. 가상 큐브를 책상 위에 맞추고 Quest에서 위치를 확인한다.
3. **헤드셋에서 배치 허용**을 켠다. 샘플 큐브 표면에서 8cm 이내에 그립이나 손가락 핀치를 가져가 잡는다. 주황색 미리보기를 확인하고 놓는다. 위치와 회전이 한 번의 편집으로 적용된다. 실행 취소와 다시 실행이 가능하다. 위치를 유지하려면 씬을 저장한다.
4. **스캔 파일 저장**을 눌러 프로젝트 밖에 보관한다. 이후 **스캔 열기**로 같은 루트 좌표계의 씬에서 다시 볼 수 있다. **미리보기 지우기**는 디스크 파일을 지우지 않는다.

## 실내 보기와 헤드셋 위치

- **실내 · 앞벽 숨김**은 한쪽 면을 숨겨 가까운 벽 너머의 실내가 보이게 한다. 스캔의 면 방향이 반대라면 **반대 면 보기**로 전환한다. **전체 · 양면 보기**에서는 안팎을 모두 그린다. **단면 높이**를 낮추면 천장과 높은 벽을 걷어낼 수 있다. 원본 삼각형에는 영향이 없다.
- **Quest 위치와 방향 표시**를 켜면 현재 활성 XR 카메라의 위치와 전방 방향을 주황색 헤드셋과 화살표로 표시한다. 시선 추적 데이터는 사용하지 않는다. 새 디버그 APK가 필요하다. 배치 허용과 독립적이며 기본값은 꺼짐이다. 신호가 0.5초 이상 없거나 추적이 끊기면 표시를 숨긴다.
- **손과 컨트롤러 표시**는 헤드셋 표시와 별개로 켠다. 왼쪽은 하늘색, 오른쪽은 분홍색이다. 한쪽마다 추적 가능한 손 관절을 최대 26개까지 연결해 그리며, 실제 Touch 컨트롤러가 추적되면 같은 쪽의 손보다 그립과 방향선을 우선 표시한다. 런타임이 조준 자세를 제공하지 않으면 그립 방향을 사용한다. 컨트롤러에서 추정한 손 모형은 그리지 않는다. 입력이 사라지면 해당 표시도 사라진다.
- 디버그 APK를 한 번 업데이트해야 새 입력 기능이 활성화된다. 헤드셋과 입력 추적은 기본적으로 꺼져 있다. 활성화된 동안에만 에디터가 요청하며 버튼 상태나 추적 이력을 저장하지 않는다.
- 방을 직접 가져온 같은 앱 세션에서는 추적 중 씬 루트 변화를 보정한다. 기기의 실제 추적 기준이 바뀌거나 앱을 다시 실행하면 스캔을 다시 가져온다. 저장한 방 파일에는 헤드셋 이동 기록이나 보정값을 넣지 않는다.

## 범위와 주의점

- 실제 방은 정적 스냅샷이다. 샘플은 시야에 큐브를 놓기 위해 루트를 이동한다. 앱 포커스 복귀, 시점 재정렬, 씬 재시작 또는 방 변경 후에는 다시 가져온다. 재정렬이 잦으면 프로젝트에서 고정 기준점을 사용한다.
- 메시가 없는 방에서는 시스템 스캔을 다시 확인한다. 평면 대체, 충돌체 생성, 자동 공간 앵커 정렬, 가구의 실시간 추적은 지원하지 않는다. 정점 20만 개, 삼각형 20만 개가 상한이다.
- 샘플은 한 번에 큐브 하나를 잡는다. Mac에서 같은 물체를 편집하면 에디터 변경이 우선한다. 연결이 끊기거나 씬을 바꾸면 배치 허용이 해제된다. 가져오기를 시작하면 배치 허용이 꺼진다.
- 방 파일에는 삼각형과 위치가 들어 있어 실제 공간의 구조를 알 수 있다. 카메라 이미지, 핀 ID, 시맨틱 라벨은 포함하지 않는다. 저장 경로의 클라우드 동기화와 공유 설정을 확인한다. 저장소에서는 `*.qlroom`을 무시하며 샘플 수출 설정에서도 제외한다. 파일은 암호화되지 않는다.

## 다른 프로젝트에 연결하기

씬 루트에서 `Live.attach(self)`로 받은 클라이언트를 보관한다. 방 기능은 루트의 `quest_room_mesh() -> Dictionary`가 `vertices: PackedVector3Array`와 `indices: PackedInt32Array`를 루트 로컬 좌표로 반환해야 한다. 오류는 `{"error": "…"}`로 반환한다. Meta 구현 예시는 저장소의 `sample/spatial.gd`에 있다.

배치 대상은 편집 중인 루트가 소유한 `quest_live` 그룹의 Node3D다. XR 추적 노드와 top-level 노드는 제외한다. 앱에서 클라이언트가 있고 `quest_edit_enabled()`가 참일 때만 잡기 입력을 처리한다. 로컬 변환을 변경한 뒤 잡고 있는 동안 `publish_transform(node, false)`, 놓을 때 `publish_transform(node, true)`를 호출한다. 임의의 게임 애니메이션은 자동으로 전송하지 않는다.

## English quick start

Enable **Quest Live Spatial** to open a local standalone `.qlroom` preview in any 3D scene. For live operations, also enable **Quest Live** from the same development build and rebuild the debug APK once. In the sample, grant spatial permission and complete a room scan. Select **Import from Quest** for a temporary root-relative mesh. Reimport after recentering. **Save scan** writes an unencrypted room file. Keep it outside shared projects. Enable **Allow placement**, grip or pinch near the cube and release to commit one undoable change. Save the scene to persist the placement. The preview itself is excluded from the scene.

The solid cutaway preview uses face shading. Switch sides if the near wall blocks the view, or lower the section height. **Show Quest pose** displays the tracked XR camera and its forward direction, independently of placement permission. It requires a new debug APK. It is off by default and pose history is never saved.

Enable **Hands and controllers** independently of head tracking. Blue indicates left and pink indicates right. Each side shows the tracked hand joints or a controller with its aim ray. The grip direction is used if aim is unavailable. Requires the matching updated debug APK.
