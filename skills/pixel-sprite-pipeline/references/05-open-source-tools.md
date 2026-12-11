# 05. PixelLab 외 오픈소스 도구 (영상 2편에서)

> 출처: "AI 게임 리소스 제작에 사용할 수 있는 오픈소스 8가지" 1편·2편(오늘코딩 Todaycoding). **자동 생성 한국어 자막 전문 + 정지 화면 4장씩만 확인**했다(영상 본체는 받지 못함). 도구 이름은 자막이 소리 나는 대로 적은 것이라, 저장소는 GitHub 검색으로 설명이 맞는 것을 찾아 대조했다. 저장소 README는 읽지 않았고 **어느 도구도 직접 돌려 보지 않았다**. 별 수·라이선스는 2026-12-11 GitHub 검색 결과.

## 5.1 언제 무엇을 (우리 파이프라인 기준)

| 필요 | 도구 | 방식 | 라이선스 |
|---|---|---|---|
| AI 그림을 진짜 도트로 정리(픽셀 크기 제각각·흐린 경계) | **PixelOE** `KohakuBlueleaf/PixelOE` | 윤곽을 먼저 보강한 뒤 축소 + 색 수 감소. 이미지 생성 아님 | Apache-2.0 |
| 타격·폭발·마법 이펙트 | **pixelfx** `patch-gg/pixelfx` | 효과 244개가 각각 작은 코드. 색 변경·좌우 반전, 스프라이트 시트로 내보내기. Claude Code 스킬 포함 | MIT |
| AI 이미지·영상 → 캐릭터 애니메이션 시트 | **sprite-gen** `aldegad/sprite-gen` | 프레임 여러 장을 시트로, 또는 영상에서 프레임 추출. 배경 제거, 반복 구간 선택 | Apache-2.0 |
| 기준 캐릭터 한 장 → 대기·걷기·달리기·공격 묶음, 맵·타일 | **agent-sprite-forge** `0x0funky/agent-sprite-forge` | 동작마다 영상을 만든 뒤 배경을 빼고 장면을 골라 정리. Claude Code·Codex 스킬 | MIT |
| 참고 이미지 → 도트 → 뼈대 → 코드로 움직임 | **codixel** `mankidev/codixel` | 프레임을 새로 그리지 않고 참고 이미지를 가공해 부위별 움직임을 코드로. 원하는 부분만 다듬기 쉬움 | MIT |
| 로컬 GPU로 자세 맞춰 다시 그리기 | **SpriteSheetDiffusion** `chenganhsieh/SpriteSheetDiffusion` | 캐릭터 이미지 + 걷는 자세 순서 → 그 자세로 다시 그림. 그래픽 카드 사양이 속도를 정함 | **라이선스 파일 없음** — 코드 참고·재배포 금지, 사용 전 저자에게 확인 |

이름을 확정하지 못한 두 가지(자막 표기 그대로):
- **"2D 이미지 모션"**[1편 0:13] — Claude Code·Codex 스킬. 휘두르기 전·휘두르는·돌아오는 자세를 먼저 그리고 사이 그림을 채운다. 기본 14프레임, 투명 PNG 또는 시트. 맞는 저장소를 찾지 못했다.
- **"픽셀 볼트"**[2편 0:51] — 색·모양·움직임을 글자로 적은 설계도를 도트·애니메이션으로 뽑는다. 에이전트가 MCP·명령어로 설계도를 고치므로 색 하나·프레임 하나만 바꿀 수 있다. PNG·GIF·시트 내보내기. 설명이 비슷한 저장소(`SimplyLiz/PIXL`, `scbrown/pixelsrc`)는 있으나 같은 도구인지 확인하지 못했다.

## 5.2 우리 게임에 넣는 순서

1. **후처리가 먼저다.** 두 영상 모두 "생성 결과를 그대로 쓰지 말고 후보정·최적화는 필수"로 끝난다[1편 1:50, 2편 1:38]. 어떤 도구로 만들었든 `scripts/sprite_post.py`(02 문서)를 통과시키고 04 문서 검수표를 본다.
2. **PixelLab이 못 하는 곳에만 쓴다.** 캐릭터 8방향·애니메이션은 PixelLab(01 문서)이 기준이다. 섞으면 화풍이 갈린다. 빈 곳:
   - 이펙트 → pixelfx. 코드로 찍는 방식이라 프레임 간 색 흔들림이 없다. combat-impact의 `hit_vfx`, game-vfx와 연결.
   - 이미 가진 그림(콘셉트 아트, 다른 생성기 결과)을 도트로 → PixelOE 후 `sprite_post.py`. PixelLab의 `/unzoom`·`/reduce-colors`(크레딧 소모)를 쓰기 전에 로컬에서 먼저 해 본다.
   - 큰 보스·용처럼 프레임을 다 그리기 비싼 것 → codixel식 부위 리그. Godot에서는 부위를 Sprite3D 자식으로 나누고 AnimationPlayer로 움직인다(character-animation 03).
3. **영상에서 프레임을 뽑는 도구(sprite-gen, agent-sprite-forge)는 발 기준선이 흔들린다.** 반드시 `sprite_post.py`의 `group` 정렬로 다시 맞추고, 반복 구간의 첫·끝 프레임이 이어지는지 확대해서 본다.
4. **라이선스**: 표의 MIT·Apache-2.0은 **도구 코드**의 라이선스다. 생성물의 권리는 도구가 부르는 이미지 모델·서비스 약관이 정한다. 상용 출시 전 각 모델 약관을 따로 확인한다. 라이선스 없는 저장소는 쓰지 않는다.

## 5.3 하지 않은 것

- 도구 설치·실행, README 정독, 출력 품질 비교. 도입하려면 캐릭터 한 장으로 시험하고 `sprite_post.py --check` 수치를 PixelLab 결과와 비교한다.
- 별 수는 인기일 뿐 품질 보증이 아니다. SpriteSheetDiffusion은 검색에 나온 저장소가 별 1개라 영상이 말한 것과 같은 저장소인지도 확실하지 않다.

## 근거

- 1편 https://www.youtube.com/shorts/_U5wuMhZXI0 — 자막 0:00~1:54 전부. "2D 이미지 모션"[0:13], "스프라이트 젠"[0:37], "픽셀 FX"[0:59], "픽셀 OE"[1:24].
- 2편 https://www.youtube.com/shorts/ZN019l8wGBg — 자막 0:00~1:53 전부. "에이전트 스프라이트 포즈"[0:04], "코디셀"[0:27], "픽셀 볼트"[0:51], "스프라이트 시트 디퓨전"[1:16].
- 저장소: https://github.com/KohakuBlueleaf/PixelOE , https://github.com/patch-gg/pixelfx , https://github.com/aldegad/sprite-gen , https://github.com/0x0funky/agent-sprite-forge , https://github.com/mankidev/codixel , https://github.com/chenganhsieh/SpriteSheetDiffusion
