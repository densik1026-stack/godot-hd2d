#!/usr/bin/env python3
"""AI 생성 픽셀 스프라이트 후처리: 알파 이진화 -> 고아 픽셀 제거 -> 공용 팔레트 양자화 -> 캔버스/기준선 정렬.

  python3 sprite_post.py frames/*.png --out out/ --colors 16 --canvas 64 64
  python3 sprite_post.py sheet.png --cell 64 64 --palette pal.hex --out out/
  python3 sprite_post.py frames/*.png --check        # 고치지 않고 결함만 보고
  python3 sprite_post.py --selftest

출력: out/frame_000.png ..., out/sheet.png(가로 --cols 칸), 표준출력에 JSON 보고서.
필요: Pillow.
"""
import argparse, json, sys
from functools import reduce
from math import gcd
from pathlib import Path
from PIL import Image


def data(im):
    # Pillow 12+ 는 getdata 를 get_flattened_data 로 바꿨다
    return im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata()


def load_frames(paths, cell):
    frames = []
    for p in paths:
        im = Image.open(p).convert("RGBA")
        if not cell:
            frames.append(im)
            continue
        cw, ch = cell
        if im.width % cw or im.height % ch:
            sys.exit(f"{p}: {im.size} 가 셀 {cw}x{ch} 의 배수가 아니다")
        for y in range(0, im.height, ch):
            for x in range(0, im.width, cw):
                frames.append(im.crop((x, y, x + cw, y + ch)))
    return frames


def binarize_alpha(im, threshold):
    """반투명(안티에일리어싱 잔재) 제거. 완전 투명 픽셀의 RGB 는 0 으로 지운다(색 번짐 방지)."""
    px = [(r, g, b, 255) if a >= threshold else (0, 0, 0, 0) for r, g, b, a in data(im)]
    out = Image.new("RGBA", im.size)
    out.putdata(px)
    return out


def remove_orphans(im):
    """8방향 이웃에 불투명 픽셀이 하나도 없는 외톨이 픽셀을 지운다. 지운 개수 반환."""
    w, h = im.size
    a = im.getchannel("A").load()
    px = im.load()
    dead = [
        (x, y)
        for y in range(h) for x in range(w)
        if a[x, y] and not any(
            a[nx, ny]
            for nx in range(max(x - 1, 0), min(x + 2, w))
            for ny in range(max(y - 1, 0), min(y + 2, h))
            if (nx, ny) != (x, y))
    ]
    for xy in dead:
        px[xy] = (0, 0, 0, 0)
    return len(dead)


def opaque_colors(frames):
    cols = {}
    for im in frames:
        for r, g, b, a in data(im):
            if a:
                cols[(r, g, b)] = cols.get((r, g, b), 0) + 1
    return cols


def read_palette(path):
    """PNG(그 안의 모든 불투명 색) 또는 Lospec .hex(한 줄에 RRGGBB)."""
    if path.suffix.lower() == ".hex":
        lines = [l.strip().lstrip("#") for l in path.read_text().splitlines() if l.strip()]
        return [tuple(int(l[i:i + 2], 16) for i in (0, 2, 4)) for l in lines]
    return sorted(opaque_colors([Image.open(path).convert("RGBA")]))


def build_palette(frames, n, merge=10):
    """모든 프레임의 불투명 픽셀을 한데 모아 하나의 팔레트를 뽑는다(프레임별로 따로 뽑으면 색이 흔들린다).
    먼저 RGB 거리 merge 이하인 색을 더 흔한 색으로 합친다. 안 하면 median cut 이 거의 같은 색들에
    칸을 낭비하고 프레임 간 색 흔들림이 남는다(합성 테스트에서 확인)."""
    kept = {}
    for c, k in sorted(opaque_colors(frames).items(), key=lambda ck: -ck[1]):
        near = next((q for q in kept if sum((a - b) ** 2 for a, b in zip(c, q)) <= merge * merge), None)
        kept[near or c] = kept.get(near or c, 0) + k
    cols = kept
    if len(cols) <= n:
        return sorted(cols)
    strip = Image.new("RGB", (sum(cols.values()), 1))
    strip.putdata([c for c, k in cols.items() for _ in range(k)])
    q = strip.quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    flat = q.getpalette()[: n * 3]
    used = {i for i in data(q)}
    return sorted({tuple(flat[i * 3: i * 3 + 3]) for i in used})


def apply_palette(im, palette):
    """디더링 없이 가장 가까운 팔레트 색으로. 알파는 그대로."""
    pal = Image.new("P", (1, 1))
    flat = [v for c in palette for v in c]
    pal.putpalette(flat + list(palette[-1]) * (256 - len(palette)))  # 남는 칸은 마지막 색 반복
    rgb = im.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
    rgb.putalpha(im.getchannel("A"))
    return binarize_alpha(rgb, 1)


def bbox(im):
    return im.getchannel("A").getbbox()  # (l, t, r, b) 또는 None


def foot_center_x(im, box, rows=2):
    """bbox 맨 아래 rows 줄(발)의 불투명 픽셀 x 평균. 팔·무기가 뻗어도 발 위치는 덜 흔들린다."""
    a = im.getchannel("A").load()
    xs = [x for y in range(max(box[3] - rows, box[1]), box[3]) for x in range(box[0], box[2]) if a[x, y]]
    return sum(xs) / len(xs)


def align(frames, canvas, margin, mode):
    """발 중앙-아래를 (canvas_w//2, canvas_h - margin) 에 놓는다.
    group: 모든 프레임에 같은 이동량(애니메이션 안의 점프·런지 보존). x 는 첫 프레임의 발, y 는 가장 낮은 프레임.
    each : 프레임마다 따로(8방향 회전본, 서로 다른 생성물 정렬용).
    """
    cw, ch = canvas
    boxes = [bbox(f) for f in frames]
    out, offsets = [], []
    ref = next((i for i, b in enumerate(boxes) if b), None)
    ground = max((b[3] for b in boxes if b), default=0)
    for f, b in zip(frames, boxes):
        dst = Image.new("RGBA", canvas)
        if b is None:  # 빈 프레임은 그대로 빈 칸
            out.append(dst); offsets.append(None); continue
        src, sb = (frames[ref], boxes[ref]) if mode == "group" else (f, b)
        dx = cw // 2 - round(foot_center_x(src, sb))
        dy = (ch - margin) - (ground if mode == "group" else b[3])
        l, t, r, bt = b[0] + dx, b[1] + dy, b[2] + dx, b[3] + dy
        if l < 0 or t < 0 or r > cw or bt > ch:
            sys.exit(f"프레임 {len(out)}: 내용({b[2]-b[0]}x{b[3]-b[1]})이 캔버스 {cw}x{ch} 밖으로 나간다. --canvas 를 키워라")
        dst.paste(f, (dx, dy))
        out.append(dst); offsets.append([dx, dy])
    return out, offsets


def pixel_scale(im):
    """같은 색이 이어지는 가로·세로 길이의 최대공약수. 1 이면 네이티브, k>1 이면 k배 확대된 그림.
    네이티브 그림에 확대된 부분이 섞인 '혼합 해상도'는 여기서 못 잡는다(눈으로 확인)."""
    w, h = im.size
    px = im.load()
    runs = []
    for lines in ([[px[x, y] for x in range(w)] for y in range(h)],
                  [[px[x, y] for y in range(h)] for x in range(w)]):
        for line in lines:
            n = 1
            for a, b in zip(line, line[1:]):
                if a == b:
                    n += 1
                else:
                    runs.append(n); n = 1
            runs.append(n)
    return reduce(gcd, runs)


def check(frames):
    """고치지 않고 결함 수치만. 프레임 간 색 흔들림 = 프레임별 색 집합이 서로 다른 정도."""
    sets = []
    rep = {"frames": len(frames), "per_frame": []}
    for im in frames:
        alphas = data(im.getchannel("A"))
        cols = set(opaque_colors([im]))
        sets.append(cols)
        c = im.copy()
        rep["per_frame"].append({
            "size": list(im.size),
            "bbox": bbox(im),
            "semi_transparent_px": sum(1 for a in alphas if 0 < a < 255),
            "colors": len(cols),
            "orphan_px": remove_orphans(c),
            "pixel_scale": pixel_scale(im),
        })
    union = set().union(*sets) if sets else set()
    common = set.intersection(*sets) if sets else set()
    rep["colors_union"] = len(union)
    rep["colors_in_every_frame"] = len(common)
    rep["sizes_equal"] = len({im.size for im in frames}) <= 1
    bottoms = {b[3] for b in (bbox(f) for f in frames) if b}
    rep["baseline_rows"] = sorted(bottoms)
    return rep


def process(frames, colors=16, palette=None, canvas=None, margin=1, mode="group", alpha_threshold=128,
            keep_orphans=False, merge=10):
    frames = [binarize_alpha(f, alpha_threshold) for f in frames]
    removed = 0 if keep_orphans else sum(remove_orphans(f) for f in frames)
    palette = palette or build_palette(frames, colors, merge)
    frames = [apply_palette(f, palette) for f in frames]
    if canvas is None:  # 기본: 가장 큰 프레임 크기 유지
        canvas = (max(f.width for f in frames), max(f.height for f in frames))
    frames, offsets = align(frames, canvas, margin, mode)
    return frames, {"palette": ["%02x%02x%02x" % c for c in palette], "canvas": list(canvas),
                    "orphans_removed": removed, "offsets": offsets}


def write(frames, out, cols):
    out.mkdir(parents=True, exist_ok=True)
    for i, f in enumerate(frames):
        f.save(out / f"frame_{i:03d}.png")
    cols = cols or len(frames)
    w, h = frames[0].size
    sheet = Image.new("RGBA", (w * cols, h * -(-len(frames) // cols)))
    for i, f in enumerate(frames):
        sheet.paste(f, ((i % cols) * w, (i // cols) * h))
    sheet.save(out / "sheet.png")


def selftest():
    def fig(ox, oy, jitter, arm=0):
        """12x20 사람 모양. 프레임마다 색이 jitter 만큼 흔들리고, 가장자리에 반투명 AA, 구석에 고아 픽셀."""
        im = Image.new("RGBA", (40, 40))
        px = im.load()
        skin, shirt, boot = (224 + jitter, 172 - jitter, 140), (40, 90 + jitter, 200 - jitter), (60 + jitter, 40, 30)
        for y in range(20):
            for x in range(12):
                c = skin if y < 6 else shirt if y < 15 else boot
                if y >= 15 and 4 <= x < 8:
                    continue  # 다리 사이
                px[ox + x, oy + y] = c + (255,)
        for x in range(arm):
            px[ox + 12 + x, oy + 8] = skin + (255,)  # 옆으로 뻗은 팔
        px[ox - 1, oy + 3] = skin + (90,)    # AA 잔재(반투명) -> 지워져야 함
        px[ox + 12, oy + 3] = skin + (200,)  # AA 잔재 -> 불투명으로 살아남고 팔레트 색이 됨
        px[1, 1] = (255, 0, 255, 255)        # 고아 픽셀
        return im

    src = [fig(5, 4, 0), fig(9, 7, 3, arm=6), fig(14, 2, -3)]
    before = check(src)
    assert before["colors_union"] > 4 and before["per_frame"][0]["semi_transparent_px"] == 2
    assert before["per_frame"][0]["orphan_px"] == 1 and len(before["baseline_rows"]) == 3

    # each: 프레임마다 발 기준 정렬 -> 기준선·발 x 가 모두 같아야 한다
    out, rep = process(src, colors=3, canvas=(48, 32), margin=1, mode="each")
    assert rep["orphans_removed"] == 3 and len(rep["palette"]) == 3, rep
    pal = {tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in rep["palette"]}
    for f in out:
        assert f.size == (48, 32)
        assert {a for a in data(f.getchannel("A"))} <= {0, 255}
        assert set(opaque_colors([f])) <= pal
        b = bbox(f)
        assert b[3] == 31, b                               # 기준선 = 높이 - margin
        assert round(foot_center_x(f, b)) in (24, 25), b   # 팔을 뻗어도 발은 가운데
    after = check(out)
    assert after["colors_union"] == after["colors_in_every_frame"] == 3   # 색 흔들림 0
    assert all(p["semi_transparent_px"] == 0 and p["orphan_px"] == 0 for p in after["per_frame"])

    # group: 프레임 사이 상대 위치(점프·런지)가 보존돼야 한다
    out, rep = process(src, colors=3, canvas=(48, 40), mode="group")
    b0, b1 = bbox(out[0]), bbox(out[1])
    assert (b1[0] - b0[0], b1[3] - b0[3]) == (9 - 5, 7 - 4), (b0, b1)
    assert rep["offsets"][0] == rep["offsets"][1] == rep["offsets"][2]
    assert max(bbox(f)[3] for f in out) == 39  # 가장 낮은 프레임이 기준선

    # 색 수가 넉넉해도 ±3 흔들린 색은 하나로 합쳐진다(merge)
    _, rep = process(src, colors=16, mode="each")
    assert len(rep["palette"]) == 3, rep["palette"]
    _, rep = process(src, colors=16, mode="each", merge=0)
    assert len(rep["palette"]) == 9, rep["palette"]

    # 고정 팔레트: 팔레트에 없는 색은 가장 가까운 색으로
    out, rep = process(src, palette=[(0, 0, 0), (230, 170, 140), (40, 90, 200)], mode="each")
    assert set(opaque_colors(out)) == {(0, 0, 0), (230, 170, 140), (40, 90, 200)}  # 부츠 -> 검정

    # 확대본 감지
    assert pixel_scale(src[0]) == 1
    assert pixel_scale(src[0].resize((160, 160), Image.Resampling.NEAREST)) == 4

    # 시트 쓰기/다시 읽기 왕복
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        out, _ = process(src, colors=3, canvas=(48, 32), mode="each")
        write(out, Path(d), cols=2)
        back = load_frames([Path(d) / "sheet.png"], (48, 32))
        assert len(back) == 4 and bbox(back[3]) is None
        assert list(data(back[1])) == list(data(out[1]))
    print("selftest PASS")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("inputs", nargs="*", type=Path)
    ap.add_argument("--out", type=Path)
    ap.add_argument("--cell", nargs=2, type=int, metavar=("W", "H"), help="입력이 시트일 때 한 칸 크기")
    ap.add_argument("--colors", type=int, default=16, help="공용 팔레트 색 수(--palette 없을 때)")
    ap.add_argument("--merge", type=int, default=10, help="이 RGB 거리 이하의 색은 하나로(0=끔)")
    ap.add_argument("--palette", type=Path, help="고정 팔레트: PNG 또는 .hex")
    ap.add_argument("--canvas", nargs=2, type=int, metavar=("W", "H"), help="출력 캔버스(기본: 입력 최대 크기)")
    ap.add_argument("--margin", type=int, default=1, help="발 아래 여백 px(텍셀 외곽선용 1)")
    ap.add_argument("--align", choices=["group", "each"], default="group")
    ap.add_argument("--alpha-threshold", type=int, default=128)
    ap.add_argument("--keep-orphans", action="store_true")
    ap.add_argument("--cols", type=int, help="sheet.png 가로 칸 수(기본: 한 줄)")
    ap.add_argument("--check", action="store_true", help="고치지 않고 결함만 보고")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.inputs:
        ap.error("입력 PNG 가 필요하다")
    frames = load_frames(a.inputs, a.cell)
    if a.check:
        print(json.dumps(check(frames), indent=1))
        return
    if not a.out:
        ap.error("--out 이 필요하다")
    palette = read_palette(a.palette) if a.palette else None
    out, rep = process(frames, a.colors, palette, tuple(a.canvas) if a.canvas else None, a.margin, a.align,
                       a.alpha_threshold, a.keep_orphans, a.merge)
    write(out, a.out, a.cols)
    rep["after"] = check(out)
    print(json.dumps(rep, indent=1))


if __name__ == "__main__":
    main()
