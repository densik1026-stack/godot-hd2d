#!/usr/bin/env python3
"""맵 크기 예산 계산기 (level-design 04 문서).

  python3 level_budget.py screen --fov 40 --dist 14 --pitch 30
  python3 level_budget.py area --speed 5 --walk 180 --encounter-every 22 --battle 75
  python3 level_budget.py --selftest
"""
import argparse
import math
import sys


def screen(fov_deg, dist, pitch_deg, aspect=16 / 9):
    """고정 카메라가 플레이어(초점)에서 보여 주는 범위(m).

    fov_deg: Camera3D.fov (Godot 기본 keep_aspect = Keep Height 이므로 세로 FOV)
    dist: 카메라~플레이어 거리(SpringArm3D.spring_length)
    pitch_deg: 카메라가 수평에서 아래로 기운 각도
    """
    half = math.radians(fov_deg) / 2
    pitch = math.radians(pitch_deg)
    width = 2 * dist * math.tan(half) * aspect  # 플레이어 깊이에서의 화면 가로폭
    cam_h = dist * math.sin(pitch)
    focus = dist * math.cos(pitch)  # 카메라 발밑에서 플레이어까지 수평 거리
    front = focus - cam_h / math.tan(pitch + half)  # 플레이어 앞(카메라 쪽) 바닥
    # 화면 위쪽 광선이 수평 이상이면 지평선이 보인다 -> 뒤를 벽/절벽/포그로 막아야 한다
    back = math.inf if pitch <= half else cam_h / math.tan(pitch - half) - focus
    return {"width": width, "front": front, "back": back}


def area(speed, walk_s, encounter_every_s=0.0, battle_s=0.0, screen_w=0.0):
    """주 경로 걷기 시간 -> 길이·전투 수·총 시간."""
    length = speed * walk_s
    battles = walk_s / encounter_every_s if encounter_every_s > 0 else 0.0
    out = {"length_m": length, "battles": battles,
           "total_min": (walk_s + battles * battle_s) / 60}
    if screen_w > 0:
        out["screens"] = length / screen_w
    return out


def _selftest():
    s = screen(40, 14, 30)
    assert abs(s["width"] - 2 * 14 * math.tan(math.radians(20)) * 16 / 9) < 1e-9
    assert 0 < s["front"] < s["back"] < math.inf  # 원근: 뒤쪽이 더 넓게 보인다
    assert screen(40, 14, 20)["back"] == math.inf  # 피치 <= FOV/2 -> 지평선 노출
    # 직하(90도)면 앞뒤 대칭이고 합이 세로 높이
    top = screen(40, 10, 90)
    assert abs(top["front"] - top["back"]) < 1e-9
    assert abs(top["front"] + top["back"] - 2 * 10 * math.tan(math.radians(20))) < 1e-9
    a = area(5, 180, 22, 75, screen_w=18)
    assert a["length_m"] == 900 and abs(a["screens"] - 50) < 1e-9
    assert abs(a["battles"] - 180 / 22) < 1e-9
    assert abs(a["total_min"] - (180 + 180 / 22 * 75) / 60) < 1e-9
    assert area(5, 60)["battles"] == 0
    print("selftest OK")


def main():
    if "--selftest" in sys.argv:
        return _selftest()
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sc = sub.add_parser("screen")
    sc.add_argument("--fov", type=float, required=True)
    sc.add_argument("--dist", type=float, required=True)
    sc.add_argument("--pitch", type=float, required=True)
    sc.add_argument("--aspect", type=float, default=16 / 9)
    ar = sub.add_parser("area")
    ar.add_argument("--speed", type=float, required=True, help="m/s")
    ar.add_argument("--walk", type=float, required=True, help="주 경로 걷기 시간(초)")
    ar.add_argument("--encounter-every", type=float, default=0, help="인카운터 평균 간격(걷는 초)")
    ar.add_argument("--battle", type=float, default=0, help="전투 1회 평균 시간(초)")
    ar.add_argument("--screen-w", type=float, default=0, help="screen 명령의 width")
    a = p.parse_args()
    if a.cmd == "screen":
        r = screen(a.fov, a.dist, a.pitch, a.aspect)
        print(f"화면 가로폭(플레이어 깊이) {r['width']:.1f} m")
        print(f"플레이어 앞(카메라 쪽) 바닥 {r['front']:.1f} m")
        if r["back"] == math.inf:
            print("플레이어 뒤: 지평선까지 보임 -> 벽/절벽/포그로 막을 것 (pitch <= fov/2)")
        else:
            print(f"플레이어 뒤 바닥 {r['back']:.1f} m")
    else:
        r = area(a.speed, a.walk, a.encounter_every, a.battle, a.screen_w)
        print(f"주 경로 길이 {r['length_m']:.0f} m" + (f" = 화면 {r['screens']:.1f}개" if "screens" in r else ""))
        print(f"예상 전투 {r['battles']:.1f}회, 총 {r['total_min']:.1f}분")


if __name__ == "__main__":
    main()
