# 99. 확인하지 못한 것

## 영상별
- [P1] 자사 생성 도구(Ludo) 홍보가 섞여 있다. 도구 명령은 설명란 기준이다. 코드는 2D(CanvasTexture, PointLight2D)라 HD-2D 대응은 추론이다.
- [P2] 셰이더 코드가 하나도 나오지 않는다(원리만). 예시 게임 이름 일부(Chicory, Gris 등)는 자막 오인식을 추정으로 고쳤다.
- [P3] 토킹헤드라 시각 예시가 없다.
- [P4] 일부 단축키는 자막 발화 기준이다. 스프레이 값 32/19 같은 작은 글씨는 저해상도로 읽었다 [t=0:08:55].
- [P5] UE4 도구(PFV, Foliage Painter, 스플라인 블루프린트)는 원리만 옮겼다. 폴리지 밀도 20.0, 스케일 0.8~1.1 같은 값은 저해상도로 읽어 생략했다. 자막 오인식 몇 곳("control plus D", "hearts")이 있다.
- [P6] 이 스킬에서는 페이싱과 필의 3요소만 썼다. 나머지는 combat-impact, character-animation 스킬에 있다.

## 스킬에서 새로 쓴 것
- SKILL.md의 "0단계 정체성"과 HD-2D JRPG 구매자 기대는 영상 밖 추론이다.
- 02 문서 2.2의 GPUParticles3D 시작값 표는 추정값이다(영상에 수치 없음).
- `scripts/sprite_sway.gdshader`는 새로 쓴 것이고 실행하지 않았다. Y-빌보드 행렬은 StandardMaterial3D 생성 코드를 기억으로 옮겼다.
- 각 절의 "⚠ HD-2D 적용"은 2D/UE 원리를 Godot 3D로 옮긴 추론이다.
