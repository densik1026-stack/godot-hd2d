#!/usr/bin/env python3
"""pixelfx 시트 JSON → Godot 4 SpriteFrames(.tres).

  python3 sheet_to_godot.py <name.json> <res://에서의 폴더, 예: fx>   → name.tres 를 JSON 옆에 쓴다
  python3 sheet_to_godot.py --selftest

PNG와 .tres를 게임의 res://<폴더>/ 에 같이 넣는다. 히트 타이밍(meta.pixelfx.act)은 표준출력에 찍는다.
"""
import json, sys, os, tempfile


def convert(json_path, res_dir):
    d = json.load(open(json_path, encoding="utf-8"))
    frames = d["frames"]
    if isinstance(frames, dict):  # Aseprite hash 형식도 받는다
        frames = list(frames.values())
    if not frames:
        raise SystemExit("프레임이 없다: " + json_path)
    fx = d["meta"].get("pixelfx", {})
    image = d["meta"]["image"]
    name = os.path.splitext(image)[0]
    fps = fx.get("fps") or round(1000 / frames[0]["duration"])
    out = ['[gd_resource type="SpriteFrames" load_steps=%d format=3]\n' % (len(frames) + 2),
           '[ext_resource type="Texture2D" path="res://%s/%s" id="1"]\n' % (res_dir.strip("/"), image)]
    for i, f in enumerate(frames):
        r = f["frame"]
        out.append('[sub_resource type="AtlasTexture" id="a%d"]\natlas = ExtResource("1")\n'
                   'region = Rect2(%d, %d, %d, %d)\n' % (i, r["x"], r["y"], r["w"], r["h"]))
    fr = ", ".join('{"duration": 1.0, "texture": SubResource("a%d")}' % i for i in range(len(frames)))
    out.append('[resource]\nanimations = [{"frames": [%s], "loop": %s, "name": &"default", "speed": %s}]\n'
               % (fr, "true" if fx.get("loop") else "false", float(fps)))
    tres = os.path.join(os.path.dirname(os.path.abspath(json_path)), name + ".tres")
    open(tres, "w", encoding="utf-8").write("\n".join(out))
    w, h = frames[0]["frame"]["w"], frames[0]["frame"]["h"]
    px, py = fx.get("pivot", [w // 2, h])
    # Sprite3D/AnimatedSprite 는 가운데 기준 → 기준점(pivot)이 노드 원점에 오게 하는 offset
    info = {"tres": tres, "frames": len(frames), "fps": fps, "loop": bool(fx.get("loop")),
            "offset_2d": [w / 2 - px, h / 2 - py], "offset_3d": [w / 2 - px, py - h / 2], "act": fx.get("act")}
    return info


def selftest():
    with tempfile.TemporaryDirectory() as t:
        fr = [{"frame": {"x": (i % 3) * 96, "y": (i // 3) * 72, "w": 96, "h": 72}, "duration": 33} for i in range(7)]
        meta = {"image": "pop.png", "pixelfx": {"fps": 30, "loop": False, "pivot": [48, 56],
                                                "act": {"hits": [{"t": 0.06, "freeze": 0.14}]}}}
        p = os.path.join(t, "pop.json")
        json.dump({"frames": fr, "meta": meta}, open(p, "w"))
        i = convert(p, "fx")
        s = open(i["tres"]).read()
        assert s.count("AtlasTexture") == 7 and "Rect2(96, 72, 96, 72)" in s, s  # 5번째 프레임 = 2행 2열
        assert 'path="res://fx/pop.png"' in s and '"loop": false' in s and '"speed": 30.0' in s
        assert i["offset_2d"] == [0.0, -20.0] and i["offset_3d"] == [0.0, 20.0], i
        json.dump({"frames": {"a": fr[0]}, "meta": {"image": "one.png"}}, open(p, "w"))
        assert convert(p, "/fx/")["fps"] == 30  # pixelfx 메타 없이 duration에서 계산
    print("selftest OK")


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        selftest()
    elif len(sys.argv) == 3:
        print(json.dumps(convert(sys.argv[1], sys.argv[2]), ensure_ascii=False, indent=1))
    else:
        sys.exit(__doc__)
