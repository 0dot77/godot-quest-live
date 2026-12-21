# Quest Live · Godot 4.8 / macOS

Mac에서 실행하는 VR Preview와 Quest에 설치된 앱을 다시 여는 MR Device를 한 툴바에 둔 실험용 플러그인이다. 이 저장소를 Godot 프로젝트로 열면 플러그인이 활성화된다. 샘플 씬은 [sample/main.tscn](sample/main.tscn)이다. 헤드셋 없이 실행하려면 다음 명령을 쓴다. 스페이스 또는 Enter로 색을 바꾸고 프레임과 입력 횟수를 확인한다.

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path . --xr-mode off
```

## 준비된 Mac에서 바로 테스트

1. Quest 개발자 모드에서 USB 데이터 케이블을 연결하고 기기 안에서 디버깅을 허용한다. USB Direct 연결은 해제해 둔다.
2. Godot에서 sample/main.tscn을 열고 Quest Live 도크의 **최초 APK 설치 및 실행**을 누른다. 이 버튼은 build/quest.apk의 키와 수신기, 연결 기기 모델을 검사한다.
3. 기기에서 공간 데이터 권한을 승인한다. A 또는 X로 지원되는 Depth 가림을 전환하고 트리거로 큐브 색을 바꾼다. 도크에서 **앱 유지 · USB 재연결**은 포트만 복구하고 **MR Device**는 앱을 다시 시작한다.

## Mac에서 VR Preview

1. [PippinVR 연결 안내](docs/vr.md)에 따라 USB Direct 세션을 연다. 이 도구는 세션을 직접 만들지 않는다.
2. 이미 열린 에디터를 닫고 저장소에서 `tools/vr-editor.sh --check` 후 `tools/vr-editor.sh`를 실행한다. 확인 결과는 런타임 환경 설정만 나타낸다.
3. Debug 메뉴에서 Synchronize Scene Changes와 Synchronize Script Changes를 켠다. VR Preview 또는 F5는 메인 씬, F6는 현재 씬으로 시험한다. 실제 OpenXR 시작 실패 시 일반 창으로 실행될 수 있다.

## Quest에서 MR Device

1. [Android 준비와 최초 설치](docs/adb.md)를 진행한다. 제공한 Quest 프리셋은 Gradle, arm64, OpenXR, 인터넷 권한과 패키지 ID를 지정한 출발점이다. Godot의 Android 빌드 템플릿과 호환되는 OpenXR Vendors 플러그인을 별도 설치하고 Meta 및 패스스루 옵션과 권한을 구성한다. 디버그 APK를 내보내기 전에 build 폴더를 만든다. 샘플 동기화만 쓸 때는 원격 파일 시스템과 원격 디버그 인자를 생략할 수 있다.
2. Quest Live 도크에서 패키지 ID가 설치한 앱과 같은지 확인하고 ADB 연결 확인을 누른다. 샘플을 열고 MR Device를 누르면 USB 포트 전달을 복구하고 앱을 **재시작**한다. USB Direct와 ADB는 각각 따로 시험한다.
3. 실행 중에는 버튼을 다시 누르지 않는다. Cube의 위치·회전·크기와 Material Override의 Albedo 색을 바꾼다. [behavior.gd](sample/behavior.gd)의 trigger_color 본문을 수정하고 저장한 뒤 트리거를 누른다. 프레임과 입력 횟수가 이어지는지 본다. 도크의 ‘적용 확인’은 앱이 같은 버전의 데이터를 적용했다고 응답한 상태다. 화면과 트리거 반응도 확인한다.
4. [Meta Environment Depth 설정](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html)을 활성화하고 기기 공간 데이터 권한을 확인한다. Android에서 알파 블렌드가 지원되면 MR로 진입한다. 세션 시작 시 확장이 지원되고 깊이 제공이 시작되면 카메라에 가림 노드를 추가한다. 미지원 시 VR 또는 일반 MR로 유지한다. CPU 거리 조회나 별도 Depth 포팅은 포함하지 않는다.

### 동기화 범위

- 에디터에서 샘플이 열려 있을 때만 현재 Cube 속성과 저장된 독립 스크립트를 보낸다. 수신기는 Android 디버그 전용이다. 변경된 스크립트의 인스턴스 상태는 초기화된다. 문법 오류나 필수 메서드 누락 시 기존 동작을 유지한다. 실행 중 예외는 복구하지 않는다.
- 앱은 ADB reverse를 통해 로컬 6088 포트에 접속한다. 매 요청의 난수와 프로젝트별 공유 키로 양방향 HMAC을 확인한다. 전송은 암호화되지 않으며 디버그 APK에는 키가 들어 있으므로 배포하지 않는다. 에디터 프로젝트 메타데이터를 지우면 키가 바뀌어 재설치해야 한다.
- 새 노드·리소스, 입력 설정, 다른 스크립트, 네이티브 플러그인, 권한 및 매니페스트 변경은 이 전송 대상에서 제외된다. 일반 내장형 APK에서는 다시 내보내 설치한다. 다른 프로젝트에 적용하려면 애드온과 함께 샘플의 수신기 로딩 및 전송 대상을 해당 씬에 맞게 수정한다.

## 검증

에디터를 닫아 6088 포트를 비운 후 저장소 루트에서 실행한다.

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --headless --xr-mode off --editor --quit-after 45 sample/main.tscn
"$G" --headless --xr-mode off --quit-after 5
"$G" --headless --xr-mode off -s tests/live_test.gd
"$G" --headless --xr-mode off -s tests/adb_test.gd
tests/vr_launcher_test.sh
tests/export_test.sh
```

Godot 4.8 stable에서 에디터 로드, 샘플 실행, 로컬 TCP 속성·함수 교체, 잘못된 서명 및 인터페이스 거부, 모의 ADB와 런타임 환경, Android 디버그·릴리스 데이터 ZIP 분리 검사를 통과했다. live_test.gd 뒤에 `-- --invalid-source`를 추가하면 의도한 파싱 오류가 출력되고 기존 인스턴스가 보존되는지도 검사한다.

**실기기 미검증** · PippinVR 1.2.0에서 헤드셋 없이 Monado 세션이 FOCUSED에 도달했다. 자동 종료 시 Monado가 멈춰 테스트 프로세스를 종료했다. Android 디버그 APK 빌드와 서명, 매니페스트, 수신기 검사를 통과했다.

- [ ] F5와 F6에서 양안 영상, 머리 6DoF, 양손 트리거 및 실제 런타임 확인
- [ ] 각 경로 10회 재실행, USB 재연결, 절전 복귀, 재승인과 재설치 횟수 기록
- [ ] 위치·함수 각각 20회 수정 후 반영 지연과 프레임 연속성 확인
- [ ] Quest 3/3S에서 책상 앞뒤 양안 가림, 경계 떨림, 권한 거부, 깊이 사용 전후 프레임 시간 비교

세부 목표와 측정 기준은 [PLAN.md](PLAN.md)에 있다.
