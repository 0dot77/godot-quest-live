# Quest Live · 1.1.0 · Godot 4.8 / macOS

**[Godot Asset Store에서 Quest Live 1.1.0 설치](https://store.godotengine.org/asset/0dot77/quest-live/)** · ZIP을 `project.godot`이 있는 폴더에 풀고 **프로젝트 설정 → 플러그인**에서 **Quest Live**를 켜세요. 방 미리보기가 필요하면 함께 포함된 **Quest Live Spatial**도 켜세요.

**[Quest Live Spatial 0.3.0](docs/scene-mesh.md)** · 저장한 스캔은 단독으로 열 수 있습니다. Quest에서 방을 가져오거나 샘플 큐브를 배치하려면 Quest Live와 디버그 앱이 필요합니다. 1.0에서 업데이트할 때는 디버그 APK를 한 번 다시 빌드해 설치하세요.

**[Quest Live 1.1.0 플러그인 다운로드 (ZIP)](https://github.com/0dot77/godot-quest-live/releases/download/v1.1.0/quest-live-1.1.0.zip)** · [SHA-256](https://github.com/0dot77/godot-quest-live/releases/download/v1.1.0/quest-live-1.1.0.zip.sha256)

기존 프로젝트에서는 ZIP을 프로젝트 루트에 풀고 프로젝트 설정 → 플러그인에서 Quest Live를 켠다. [통합 가이드](docs/integration.md)에 따라 수신기를 연결하고 동기화 대상을 저장한 뒤 디버그 APK를 내보낸다. 샘플은 전체 저장소에만 포함된다. [MIT 라이선스](LICENSE) · [보안 안내](SECURITY.md) · [공간 메시 활용](docs/scene-mesh.md)

Quest에 설치한 디버그 앱을 실행한 채 Mac의 Godot 에디터에서 씬과 코드를 수정한다. USB로 시작하고 동기화를 확인한 뒤 무선으로 전환할 수 있다. 툴바에서 MR Device는 앱을 재시작한다. Mac의 VR Preview는 실험 기능이며 종료 시 멈출 수 있다. 이 저장소를 Godot 프로젝트로 열면 플러그인이 활성화된다. 샘플 씬은 [sample/main.tscn](sample/main.tscn)이다. 헤드셋 없이 실행하려면 다음 명령을 쓴다. 스페이스 또는 Enter로 색을 바꾸고 프레임과 입력 횟수를 확인한다.

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path . --xr-mode off
```

## 도크 사용법

| 설정 | 라이브 |
|---|---|
| <img src="docs/store/setup-ko.png" width="272" alt="패키지 ID와 ADB 연결 확인"> | <img src="docs/store/live-ko.png" width="272" alt="Quest에서 실행과 USB 재연결"> |

처음에는 **설정 → ADB 연결 확인**으로 기기를 찾는다. 디버그 앱을 설치했다면 **라이브 → Quest에서 실행**을 누른다. 작업 도중 케이블만 다시 연결했다면 **재연결**을 눌러 앱 상태를 유지한다. 로고 옆의 주황색 ‘앱 연결 대기’는 아직 앱의 응답을 기다리는 상태다. 연결 후에는 민트색 ‘USB 연결됨’과 최근 변경 확인 시간이 표시된다.

## 준비된 Mac에서 바로 테스트

1. Quest 개발자 모드에서 USB 데이터 케이블을 연결하고 기기 안에서 디버깅을 허용한다. USB Direct 연결은 해제해 둔다.
2. Godot에서 sample/main.tscn을 열고 Quest Live 도크의 **설정 → 샘플 설치 및 실행**을 누른다. 이 버튼은 build/quest.apk의 키와 수신기, 연결 기기 모델을 검사한다.
3. 기기에서 공간 데이터 권한을 승인한다. A 또는 X로 지원되는 Depth 가림을 전환하고 트리거로 큐브 색을 바꾼다. 도크에서 **재연결**은 포트만 복구하고 **MR Device**는 앱을 다시 시작한다.

## Mac에서 VR Preview

1. [PippinVR 연결 안내](docs/vr.md)에 따라 USB Direct 세션을 연다. 이 도구는 세션을 직접 만들지 않는다.
2. 이미 열린 에디터를 닫고 저장소에서 `tools/vr-editor.sh --check` 후 `tools/vr-editor.sh`를 실행한다. 확인 결과는 런타임 환경 설정만 나타낸다.
3. Debug 메뉴에서 Synchronize Scene Changes와 Synchronize Script Changes를 켠다. VR Preview 또는 F5는 메인 씬, F6는 현재 씬으로 시험한다. 실제 OpenXR 시작 실패 시 일반 창으로 실행될 수 있다.

## Quest에서 MR Device

1. [Android 준비와 최초 설치](docs/adb.md)를 진행한다. 제공한 Quest 프리셋은 Gradle, arm64, OpenXR, 인터넷 권한과 패키지 ID를 지정한 출발점이다. Godot의 Android 빌드 템플릿과 호환되는 OpenXR Vendors 플러그인을 별도 설치하고 Meta 및 패스스루 옵션과 권한을 구성한다. 디버그 APK를 내보내기 전에 build 폴더를 만든다. 샘플 동기화만 쓸 때는 원격 파일 시스템과 원격 디버그 인자를 생략할 수 있다.
2. Quest Live 도크에서 패키지 ID가 설치한 앱과 같은지 확인하고 ADB 연결 확인을 누른다. 샘플을 열고 MR Device를 누르면 USB 포트 전달을 복구하고 앱을 **재시작**한다. USB Direct와 ADB는 각각 따로 시험한다.
3. 실행 중에는 버튼을 다시 누르지 않는다. Cube의 위치·회전·크기와 Material Override의 Albedo 색을 바꾼다. [behavior.gd](sample/behavior.gd)의 trigger_color 본문을 수정하고 저장한 뒤 트리거를 누른다. 프레임과 입력 횟수가 이어지는지 본다. 도크의 ‘적용 확인’은 앱이 같은 버전의 데이터를 적용했다고 응답한 상태다. 화면과 트리거 반응도 확인한다.
4. [Meta Environment Depth 설정](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html)을 활성화하고 기기 공간 데이터 권한을 확인한다. Android에서 알파 블렌드가 지원되면 MR로 진입한다. 기본값은 깊이 가림 꺼짐이다. 앱에 포커스가 돌아올 때 큐브가 시선 앞 85cm에 배치되고 이후 그 자리에 고정된다. 미지원 시 VR 또는 일반 MR로 유지한다. CPU 거리 조회나 별도 Depth 포팅은 포함하지 않는다.

### 헤드셋 조작

| 입력 | 동작 |
|---|---|
| 그립 또는 왼손 검지·엄지 집기 | 큐브와 숫자를 다시 정면에 배치 |
| 트리거 또는 오른손 검지·엄지 집기 | 큐브 색 변경 |
| A / X | 지원 기기의 깊이 가림 전환 |
| B | 오른쪽 컨트롤러 위치에 로컬 공간 앵커 추가 |
| 오른쪽 스틱 누르기 | 25cm 안에 있는 가장 가까운 핀 제거 |
| Y | 인식한 공간의 사물 분류 표시 전환 |
| 왼쪽 스틱 누르기 | 지원 기기에서 시스템 공간 스캔 요청 |

공간 데이터 권한을 허용해야 공간 기능이 켜진다. 핀 식별자는 앱 내부의 user://quest_live_pins.json에 저장한다. 방 영상은 에디터로 전송하지 않는다. Spatial 0.3.0에서 [Quest 3 실기기 검증](docs/compatibility.md)을 통해 양손과 양쪽 Touch 컨트롤러의 실시간 움직임, 손과 컨트롤러 간 자동 전환을 확인했다. 앵커 복원, 공간 분류 표시와 가림 효과는 추가 검증이 필요하다.

### 다른 프로젝트에서 사용하기

1. `tools/package-addon.sh`로 애드온 ZIP을 생성해 대상 프로젝트 루트에 풀고 플러그인을 활성화한다.
2. 실행할 씬 루트의 `_ready()`에서 `preload("res://addons/quest_live/runtime/live.gd").attach(self)`를 한 번 호출한다.
3. 에디터에서 씬 소유 Node3D들을 선택한 뒤 도크의 **라이브 → 동기화**를 누르고 저장한다. XR 추적 노드는 제외한다.
4. 선택 사항으로 독립 RefCounted 인스턴스를 담는 behavior 변수와 문자열 메타데이터 quest_script(스크립트 경로), quest_method(필수 메서드명)를 지정한다. [통합 예시](docs/integration.md)를 참고한다.
5. 인터넷 권한이 있는 Android 디버그 빌드를 설치하고 도크에서 패키지 ID를 맞춘다. 최초 설치 버튼은 번들 샘플 전용이다. 일반 프로젝트는 adb install 후 MR Device로 실행한다.

### 1.1로 업그레이드

기존 프로젝트를 저장하고 에디터를 닫은 뒤 애드온 폴더를 교체한다. 1.1 디버그 앱을 한 번 설치하면 대용량 전송이 끊어져도 같은 앱과 에디터가 실행 중인 동안 수신한 위치에서 이어진다. 케이블을 다시 연결한 뒤 **재연결**을 누른다. 전송 중에는 **전송 취소**로 기존 씬을 유지할 수 있다. 마지막 조각이 전송된 뒤 적용 단계에서는 취소할 수 없다. 새 저장은 대기 중인 전송을 대체한다.

### 씬 핫 리로드

1. 1.1 수신기가 포함된 디버그 APK를 한 번 설치한다. Android 내보내기가 구성되어 있으면 **설정 → 빌드·설치 후 실행**을 사용한다. 이 작업은 저장된 프로젝트를 빌드하며 기기 앱을 다시 시작한다. 에디터에서는 기기에서 실행 중인 메인 씬을 연다.
2. 노드를 추가하거나 삭제하고 모델·재질을 바꾼 뒤 씬을 저장한다. **라이브 → 저장한 씬 다시 불러오기**를 누른다.
3. **저장 시 자동 리로드**를 켜면 다음 저장부터 자동 전송된다. 첫 전송 후 참조한 외부 리소스 저장과 재가져오기도 감지한다. 새 노드의 위치까지 연속으로 편집하려면 **동기화**를 누르고 씬을 저장한다.
4. 전체 씬은 앱 안에서 다시 만들어지며 생성자와 `_ready()`도 다시 실행된다. 같은 경로·클래스·스크립트의 노드에서는 타입이 같은 일반 변수(점수, 문자열, 벡터 등)를 자동 복원한다. `@export`와 밑줄로 시작하는 필드, 배열·딕셔너리·객체는 제외한다. 노드 메타데이터에 `quest_reset = true`를 지정하면 초기화한다. 복잡한 상태는 각 노드의 `quest_save()`와 `quest_restore(value)`에서 직접 넘긴다. 두 함수가 있으면 자동 복원을 대체한다. 샘플은 프레임 수, 입력 횟수, 배치와 Depth 설정을 복구한다. 저장하지 않은 변경이나 앱 종료 후까지 유지되는 설치 방식은 아니다.

### 동기화 범위

- 현재 씬과 기기 씬의 경로가 일치할 때 quest_live 그룹의 로컬 변환, 표시 상태, 재질 색, 조명 색·세기, Label3D 텍스트와 지정한 스크립트를 갱신한다. 수신기는 Android 디버그 전용이다. quest_save()와 quest_restore(value)로 상태를 넘길 수 있다. 문법 오류나 필수 메서드 누락 시 기존 동작을 유지한다. 실행 중 예외는 복구하지 않는다.
- 앱은 ADB reverse를 통해 로컬 6088 포트에 접속한다. 매 요청의 난수와 프로젝트별 공유 키로 양방향 HMAC을 확인한다. 전송은 암호화되지 않으며 디버그 APK에는 키가 들어 있으므로 배포하지 않는다. 에디터 프로젝트 메타데이터를 지우면 키가 바뀌어 재설치해야 한다.
- 씬에 연결한 외부 GDScript와 고정 경로의 `preload()`, 파일 경로 기반 `extends` 의존성은 함께 전송한다. 전체 씬은 직렬화 기준 256 MiB, 파일당 128 MiB, 최대 512개다. 대용량 씬을 불러올 때 일시적으로 멈출 수 있다. 동적 로드, 새 전역 클래스, 입력 설정, 네이티브 플러그인, 권한과 매니페스트 변경에는 새 빌드가 필요할 수 있다.

## 검증

에디터를 닫아 6088 포트를 비운 후 저장소 루트에서 실행한다.

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --headless --xr-mode off --editor --quit-after 45 sample/main.tscn
"$G" --headless --xr-mode off --quit-after 5
"$G" --headless --xr-mode off -s tests/live_test.gd
"$G" --headless --xr-mode off -s tests/adb_test.gd
"$G" --headless --xr-mode off -s tests/runtime_test.gd
"$G" --headless --xr-mode off --max-fps 90 -s tests/iteration_test.gd
tests/vr_launcher_test.sh
tests/export_test.sh
```

Godot 4.8 stable에서 에디터 로드, 샘플 실행, 로컬 TCP 속성·함수 교체, 잘못된 서명 및 인터페이스 거부, 모의 ADB와 런타임 환경, Android 디버그·릴리스 데이터 ZIP 분리 검사를 통과했다. live_test.gd 뒤에 `-- --invalid-source`를 추가하면 의도한 파싱 오류가 출력되고 기존 인스턴스가 보존되는지도 검사한다.

**Quest 3 네이티브 실측** · 같은 프로세스에서 텍스처가 있는 GLB와 스크립트를 포함한 씬 교체 10회를 확인했다. 전송 연결을 끊은 회차는 270,000바이트부터 재개됐다. 이전 테스트에서는 위치와 함수 변경 40건 모두 적용 응답을 받았다. [측정 조건과 한계](docs/compatibility.md)를 참고한다.

**Mac USB Direct 실기기 미검증** · PippinVR 1.2.0에서 헤드셋 없이 Monado 세션이 FOCUSED에 도달했다. 자동 종료 시 Monado가 멈춰 테스트 프로세스를 종료했다. Android 디버그 APK 빌드와 서명, 매니페스트, 수신기 검사를 통과했다.

- [ ] F5와 F6에서 양안 영상, 머리 6DoF, 양손 트리거 및 실제 런타임 확인
- [ ] 각 경로 10회 재실행, USB 재연결, 절전 복귀, 재승인과 재설치 횟수 기록
- [ ] 위치·함수 각각 20회 수정 후 반영 지연과 프레임 연속성 확인
- [ ] Quest 3/3S에서 책상 앞뒤 양안 가림, 경계 떨림, 권한 거부, 깊이 사용 전후 프레임 시간 비교

세부 목표와 측정 기준은 [PLAN.md](PLAN.md)에 있다.

## 무선으로 연결하기

1. Mac과 Quest를 신뢰하는 같은 Wi-Fi에 연결한다. USB를 연결하고 디버그 앱과 동기화할 씬을 연다.
2. **Quest Live → 설정 → USB로 무선 ADB 켜기**를 누르고 안내를 확인한다. **무선 동기화 확인 완료**가 표시된 뒤 케이블을 뺀다.
3. 같은 에디터 세션에서 연결이 끊기면 **라이브 → 재연결**을 누른다. IP가 바뀌거나 에디터를 다시 열면 USB로 다시 설정한다.
4. 작업을 마치기 전에 USB를 다시 연결하고 **USB 전용 · 무선 ADB 끄기**를 누른다. 에디터만 닫아도 TCP 5555 포트가 열려 있을 수 있다. 이 방식은 암호화되지 않으므로 공용 네트워크에서는 사용하지 않는다.
