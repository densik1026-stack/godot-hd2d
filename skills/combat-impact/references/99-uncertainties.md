# 99. 확인하지 못한 것

## 영상별
- [I1] knockback의 `_process` 본문, hit_fx 하위 함수(`_impact`, `_ring`, `_sparks`, `_dust`) 본문, sword_trail의 export 값, SFX 호출 줄은 화면에 나오지 않았다 [t=0:03:40] [t=0:04:37]. 크리 숫자 색 값도 미확인이다. 원본은 2D라 3D 변환은 모두 추론이다.
- [I2] Scale Curve의 점 값, Vertical Fade 최종값, 데칼 중간 키의 정확한 시간을 확인하지 못했다 [t=0:05:08] [t=0:13:15] [t=0:16:42]. 충돌 지점에 인스턴스하는 코드는 영상에 없다.
- [I3] 유료 UE5 플러그인 시연이다. 색수차, 방사형 블러, 흑백 실루엣 임팩트 프레임은 설정을 보여 주지 않았다(팩 썸네일만). Blood Splatter, Smooth Pulse, Lingering 곡선 모양과 플래시 색의 파랑 값, 저항 공식은 읽지 못했다.
- [I4] 트윈 코드 슬라이드 윗줄이 흐리다. EQUATION 2.0이 어떤 곡선인지 나오지 않는다 [t=0:05:00]. 흔들림, 플래시, 넉백 수치는 없다.
- [I5] 팁 2의 "shake"가 화면 흔들림인지 스프라이트 흔들림인지 모호하다 [t=0:01:35].
- [I6] 예시 게임 이름 일부는 자막 오인식을 화면으로 고쳤다(예: Celeste) [t=0:15:55].

## 스킬에서 새로 쓴 것
- `scripts/impact_fx.gd`, `scripts/sprite_flash.gdshader`는 I1의 2D 코드를 3D로 옮긴 것이다. 실행하지 않았다. 넉백 미터 값, 최대 흔들림 0.12m, 숫자 크기, Label3D 설정은 추정값이다.
- sprite_flash.gdshader의 Y-빌보드 행렬은 StandardMaterial3D가 생성하는 코드를 기억으로 옮겼다. Godot 버전에 따라 다를 수 있다. Sprite3D가 material_override 셰이더에 텍스처를 자동으로 넣어 주는지 확인하지 못해, 스크립트가 직접 넣게 했다.
- 03 문서(JRPG 타임라인, 등급별 배분, 분위기 규칙)는 추론이다.
