# Mac에서 Play를 눌러 Quest로 테스트하기

목표는 헤드셋을 쓴 채 Mac에서 실행·수정·재실행하고, 매번 APK를 빌드하거나 Quest 메뉴를 다시 열지 않는 것이다. 첫 연결과 권한 승인은 별도로 측정한다.

## 1. 첫날에 결정할 것 — USB Link로 Godot를 직접 실행할 수 있는가

이 Mac은 Apple Silicon, macOS 27.2.1, Godot 4.8 stable (6b1d9928d), Android 내보내기 템플릿 4.8을 갖췄다. PATH와 Godot의 Android SDK 설정 경로에서 adb를 찾지 못했다. 기종과 Horizon OS 버전은 미확인이다. 아래는 구현 전 계획이며 실측값은 없다.

**Opus 5.5 담당** · [Meta 공식 Link](https://developers.meta.com/vr/documentation/unity/unity-link/)는 Windows 전용이다. [PippinVR v1.2.0](https://github.com/triscuitcircuit/PippinVR/tree/v1.2.0#usb-direct-questlink)의 USB Direct를 먼저 시험한다. 화면 공유용 APK USB 모드는 이 검증에서 제외한다.

1. Quest 기종·OS, USB 데이터 연결, PippinVR 및 Godot 버전을 기록한다. PippinVR에서 Connect USB를 누르고 헤드셋 빠른 설정에서 연결한다.
2. Godot Mobile 렌더러와 Vulkan/MoltenVK로 작은 OpenXR 씬을 만든다. XROrigin3D, XRCamera3D, 양손 컨트롤러, 트리거로 색이 바뀌는 큐브, 프레임 카운터를 넣는다. 먼저 PippinVR에서 실행 가능한 Godot 앱으로 양안 표시와 6DoF를 확인한다.
3. [DirectMonadoSession.swift](https://github.com/triscuitcircuit/PippinVR/blob/v1.2.0/pippinVR-Server/Sources/pippinvr-server/DirectMonadoSession.swift)의 런타임 매니페스트와 실행 환경을 확인한다. 같은 환경을 전용 실행 스크립트에서 Godot 에디터와 자식 프로세스에만 전달한다. F5와 F6 각각에서 실제 선택된 런타임, 입력, 종료 후 재접속을 기록한다. 내보낸 앱만 열리는 경우 에디터 연동은 미완료로 판정한다.
4. Godot의 Synchronize Scene Changes와 Synchronize Script Changes를 켠다. 큐브 위치와 트리거 함수 본문을 바꾸고 프레임 카운터가 유지되는지 확인한다. 10회 실행·중지 및 절전 복귀를 시험한다. 재접속이 불안정하면 원인을 런타임·에디터 실행 환경·USB로 구분한다.
5. 반나절 안에 양안 출력과 입력이 안 되면 2번 경로를 우선한다. 전체 스트리밍 런타임 개발은 별도 판단한다. PippinVR은 외부 의존성으로 두고, 배포 전 GPL 조건을 확인한다.

## 2. Quest에서 직접 실행하는 MR 미리보기

**GPT-6.2 Sol 담당** · 1번과 병렬 진행한다. 같은 테스트 씬을 쓰되 실행 방식은 분리한다.

- Android SDK platform-tools, JDK, 개발자 모드와 USB 디버깅 승인을 확인한다. [Android XR 배포 설정](https://docs.godotengine.org/en/stable/tutorials/xr/deploying_to_android.html)에 따라 Gradle, OpenXR, Meta를 구성하고 [Vendors 5.2.1](https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.1-stable)을 후보로 고정한다. 프로젝트별 디버그 APK를 한 번 설치한다.
- [Godot 디버그 메뉴](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/overview_of_debugging_tools.html)에서 원격 디버그와 두 동기화 옵션을 켠다. 일반 배포와 Small Deploy를 비교한다. 위치·색·함수 본문·새 리소스를 각각 바꾸고 실행 중, 재시작 후, 재설치 후 중 언제 바뀌는지 기록한다.
- **주의** Godot 4.8의 [에디터](https://github.com/godotengine/godot/blob/4.8-stable/editor/debugger/script_editor_debugger.cpp)는 reload_scripts에 경로를 보내며 [GDScript](https://github.com/godotengine/godot/blob/4.8-stable/modules/gdscript/gdscript.cpp)는 파일을 다시 읽는다. [원격 파일 시스템](https://github.com/godotengine/godot/blob/4.8-stable/core/io/remote_filesystem_client.cpp)은 시작 시 캐시를 동기화한다. 저장한 새 소스가 실행 중에도 전달되는지는 함수 결과로 판정한다.
- 누락된 기능만 추가한다. 먼저 에디터 버튼 하나로 [ADB reverse](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/export/export_plugin.cpp) 연결과 설치된 앱 실행·재접속을 자동화한다. 이후 필요하면 디버그 전용 통신으로 변경된 독립 GDScript를 전달한다. 허용된 프로젝트 경로와 세션 토큰을 검사하고 새 코드의 파싱 실패 시 기존 동작을 유지한다. 릴리스에는 수신기를 포함하지 않는다.
- XR 세션과 입력은 상위 노드에 유지한다. 콘텐츠만 교체하고 필요한 상태는 명시적으로 복원한다. 복잡한 상속·시그널 변경은 씬 재시작, 네이티브 플러그인·권한·매니페스트 변경은 재빌드로 안내한다.

## 3. 패스스루와 Depth

**GPT-6.2 Sol 담당, Fable 5.2가 지원 범위 교차 검토** · 우선 Quest 3/3S 기준. PippinVR 문서는 Direct 모드 패스스루 미지원으로 설명하고 코드에는 관련 설정이 있다. 런타임이 앱에 노출하는 확장과 실제 영상을 확인하기 전에는 지원으로 간주하지 않는다.

1. Quest 네이티브 빌드에서 패스스루를 먼저 검증한다. Meta Environment Depth 설정과 공간 데이터 권한을 확인한다. [공식 가이드](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html)에 따라 session_begun에서 지원을 확인하고 깊이 제공을 시작한다. XRCamera3D 아래 OpenXRMetaEnvironmentDepth를 둔다.
2. 실제 책상 앞뒤로 가상 큐브를 이동한다. 양안 가림, 머리 이동 시 경계 떨림, 깊이 사용 전후 프레임 시간, 절전 복귀를 기록한다. 미지원·권한 거부 시 가림만 끄고 계속 실행한다.
3. [기본 GPU 가림](https://godotvr.github.io/godot_openxr_vendors/api/class_openxrmetaenvironmentdepth.html)을 먼저 완료한다. CPU 거리 조회와 부드러운 경계 처리는 별도 과제다. [Vulkan 읽기 관련 PR](https://github.com/GodotVR/godot_openxr_vendors/pull/520)을 사용 버전과 대조한다.

## 4. 통합과 통과 기준

두 경로를 같은 Godot 도구 모음의 VR Preview와 MR Device로 제공한다. 런타임과 연결 상태, 재빌드 필요 여부를 표시한다. USB Direct와 ADB 전환은 따로 시험하고 동시 연결을 전제하지 않는다.

| 실험 | 제안 목표 | 기록 방법 |
|---|---|---|
| 연결 후 Play | 3초 이내 첫 상호작용 | 10회 중앙값과 최댓값, 헤드셋 조작 횟수 |
| 위치 변경 / 함수 저장 | 각각 0.5초 / 2초 이내 | 각 20회, 새 값 표시와 카운터 연속성 |
| 반복 작업 | 10회 연속 재설치 없이 실행 | 연결 끊김, 재승인, 충돌 횟수 |
| MR 가림 | 양안 앞뒤 판정 일치 | 깊이 켜기·끄기 비교, 프레임 시간 |

예상 작업량은 장비 준비 후 1일 탐색, 2~4일 실행 자동화와 MR 샘플, 필요할 때만 3~5일 제한된 스크립트 전송 실험이다. 런타임 자체 수정은 추정에서 제외한다. 첫날 결과물은 재현 명령, 로그, 기능별 통과표다.

## 5. 오픈소스 공개 준비

목표는 Mac에서 헤드셋을 쓴 채 Play하고 XR 세션을 유지하면서 씬과 코드를 반복 수정하는 것이다. 현재 구현 범위와 재현 절차는 [영어 README](README.md)와 [한국어 가이드](README.ko.md)에 기록한다. [기기별 검증표](docs/compatibility.md)에서 모의 결과와 실측값을 분리한다.

- [기여 안내](CONTRIBUTING.md)와 [공개 전 점검표](docs/release.md)를 유지한다. 자체 코드 MIT 채택 여부와 외부 구성요소별 재배포 조건을 검토한 뒤 공개한다.
- 실기기 검증 후 Play → 큐브 이동 → 네이티브 Depth 가림을 촬영하고 실행 경로 전환을 표시한다.
- 샘플 의존성을 분리한 뒤 Godot Asset Library 배포를 준비한다. 엔진이나 Vendors 문제는 최소 재현 프로젝트와 함께 업스트림에 제안한다.

## 6. 1.0.0 검증 범위

1.0은 Quest 네이티브 USB 워크플로를 대상으로 한다. PippinVR 미리보기와 공간 인식 샘플은 별도 검증 대상이다.

- [x] Quest 3에서 GLB·텍스처와 외부 스크립트가 포함된 씬 10회 교체, 변수 유지 및 원래 씬 복원
- [x] 전송 도중 소켓 연결을 끊고 이어받기, 로컬 전송 취소 및 임시 파일 삭제

- [x] 프로젝트별 노드 선택, 다중 속성 검증, 독립 스크립트 교체와 선택적 상태 전달
- [x] 손끝 표시와 집기 판정, 로컬 앵커 저장·복원, 공간 레이블과 스캔 요청 구현
- [x] Android 디버그 APK와 애드온 ZIP 생성, 로컬 반복 변경 40회 통과
- [ ] Quest에서 최초 설치, 손·컨트롤러 전환, 절전 복귀, 권한 거부와 앵커 복원 확인
- [ ] PippinVR 종료 대기 원인 해결 및 실제 USB Direct Play/Stop 10회 확인
- [ ] 실기기 지연과 양안 가림 결과를 검증표에 기록하고 배포 조건 검토 후 안정 버전 결정
